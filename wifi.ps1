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
                ($medium -eq 9) -or ("$medium" -match 'WirelessLan|Native802_11')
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

    $activeAdapter = $wifiAdapters |
        Where-Object { $_.Status -eq 'Up' } |
        Select-Object -First 1

    if (-not $activeAdapter) {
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

    $profile = Get-NetConnectionProfile -InterfaceIndex $activeAdapter.ifIndex -ErrorAction SilentlyContinue |
        Select-Object -First 1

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
