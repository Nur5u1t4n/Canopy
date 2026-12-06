param(
    [ValidateSet('state')]
    [string]$Mode = 'state'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Write-Result {
    param([hashtable]$Value)
    $Value | ConvertTo-Json -Compress -Depth 4
}

try {
    $wifiAdapters = @(
        Get-NetAdapter -IncludeHidden -ErrorAction Stop |
            Where-Object {
                $medium = $_.NdisPhysicalMedium
                ($medium -in @(1, 9)) -or ("$medium" -match 'WirelessLan|Native802_11')
            }
    )

    if ($wifiAdapters.Count -eq 0) {
        Write-Result @{
            status = 'not-found'
            ssid = $null
            adapter = $null
            signalStrength = $null
        }
        exit 0
    }

    $activeAdapters = @(
        $wifiAdapters |
            Where-Object { $_.Status -eq 'Up' }
    )

    if ($activeAdapters.Count -eq 0) {
        $disabledAdapter = $wifiAdapters |
            Where-Object { $_.Status -eq 'Disabled' } |
            Select-Object -First 1

        if ($disabledAdapter) {
            Write-Result @{
                status = 'disabled'
                ssid = $null
                adapter = $disabledAdapter.Name
                signalStrength = $null
            }
        }
        else {
            Write-Result @{
                status = 'disconnected'
                ssid = $null
                adapter = ($wifiAdapters | Select-Object -First 1).Name
                signalStrength = $null
            }
        }
        exit 0
    }

    $activeAdapter = $null
    $profile = $null

    foreach ($adapter in $activeAdapters) {
        $candidateProfile = Get-NetConnectionProfile -InterfaceIndex $adapter.ifIndex -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if ($null -ne $candidateProfile) {
            $activeAdapter = $adapter
            $profile = $candidateProfile
            break
        }
    }

    if ($null -eq $activeAdapter) {
        $activeAdapter = $activeAdapters | Select-Object -First 1
    }

    if ($null -ne $profile) {
        $ssid = if ([string]::IsNullOrWhiteSpace($profile.Name)) { $null } else { $profile.Name }
        Write-Result @{
            status = 'connected'
            ssid = $ssid
            adapter = $activeAdapter.Name
            signalStrength = $null
            interfaceIndex = $activeAdapter.ifIndex
            networkCategory = [string]$profile.NetworkCategory
            ipv4Connectivity = [string]$profile.IPv4Connectivity
            ipv6Connectivity = [string]$profile.IPv6Connectivity
        }
    }
    else {
        Write-Result @{
            status = 'disconnected'
            ssid = $null
            adapter = $activeAdapter.Name
            signalStrength = $null
            interfaceIndex = $activeAdapter.ifIndex
        }
    }
}
catch {
    Write-Result @{
        status = 'error'
        message = $_.Exception.Message
        ssid = $null
        adapter = $null
        signalStrength = $null
    }
    exit 0
}
