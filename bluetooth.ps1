<#
Bluetooth management script for Canopy bar
Modes: state, toggle, devices, available, pair

Uses the WinRT Radio / Bluetooth APIs (Windows.Devices.Radios,
Windows.Devices.Enumeration) - the same mechanism the Windows Settings
Bluetooth page uses. Works from a normal, non-elevated process.
#>

param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('state', 'toggle', 'devices', 'available', 'pair')]
    [string]$Mode,

    [string]$Id
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

Add-Type -AssemblyName System.Runtime.WindowsRuntime

$asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and
    $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
})[0]

function Await($WinRtTask, $ResultType) {
    $asTask = $asTaskGeneric.MakeGenericMethod($ResultType)
    $netTask = $asTask.Invoke($null, @($WinRtTask))
    $netTask.Wait(-1) | Out-Null
    $netTask.Result
}

[Windows.Devices.Radios.Radio, Windows.System.Devices, ContentType=WindowsRuntime] | Out-Null
[Windows.Devices.Enumeration.DeviceInformation, Windows.Devices.Enumeration, ContentType=WindowsRuntime] | Out-Null
[Windows.Devices.Bluetooth.BluetoothDevice, Windows.Devices.Bluetooth, ContentType=WindowsRuntime] | Out-Null

function Get-BluetoothRadio {
    $radios = Await ([Windows.Devices.Radios.Radio]::GetRadiosAsync()) ([System.Collections.Generic.IReadOnlyList[Windows.Devices.Radios.Radio]])
    $radios | Where-Object { $_.Kind -eq [Windows.Devices.Radios.RadioKind]::Bluetooth } | Select-Object -First 1
}

function Get-BluetoothState {
    $radio = Get-BluetoothRadio
    if (-not $radio) {
        return [pscustomobject]@{ enabled = $false; present = $false }
    }
    [pscustomobject]@{
        enabled = $radio.State -eq [Windows.Devices.Radios.RadioState]::On
        present = $true
    }
}

function Set-BluetoothState {
    param([bool]$Enable)

    $radio = Get-BluetoothRadio
    if (-not $radio) {
        throw 'Bluetooth adapter not found'
    }

    $target = if ($Enable) {
        [Windows.Devices.Radios.RadioState]::On
    } else {
        [Windows.Devices.Radios.RadioState]::Off
    }

    $status = Await ($radio.SetStateAsync($target)) ([Windows.Devices.Radios.RadioAccessStatus])
    if ($status -ne [Windows.Devices.Radios.RadioAccessStatus]::Allowed) {
        throw "Bluetooth radio change was not allowed ($status)"
    }

    # Give the stack a moment to settle before the caller re-reads the state.
    Start-Sleep -Milliseconds 600
}

function Format-DeviceName {
    param([string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name)) {
        return 'Bluetooth device'
    }
    return $Name
}

function ConvertTo-JsonArray {
    param($Items)

    $items = @($Items)
    if ($items.Count -eq 0) {
        return '[]'
    }
    ConvertTo-Json -InputObject $items -Compress -Depth 4
}

function Get-BluetoothDevices {
    # Paired devices.
    $selector = [Windows.Devices.Bluetooth.BluetoothDevice]::GetDeviceSelectorFromPairingState($true)
    $infos = Await ([Windows.Devices.Enumeration.DeviceInformation]::FindAllAsync($selector)) ([Windows.Devices.Enumeration.DeviceInformationCollection])

    $devices = foreach ($info in $infos) {
        $connected = $false
        try {
            $device = Await ([Windows.Devices.Bluetooth.BluetoothDevice]::FromIdAsync($info.Id)) ([Windows.Devices.Bluetooth.BluetoothDevice])
            if ($device) {
                $connected = $device.ConnectionStatus -eq [Windows.Devices.Bluetooth.BluetoothConnectionStatus]::Connected
            }
        } catch {
            # Ignore: a device may be unreachable while the radio is off.
        }

        [pscustomobject]@{
            Id        = $info.Id
            Name      = Format-DeviceName $info.Name
            Paired    = $true
            Connected = [bool]$connected
        }
    }

    $devices = @($devices | Sort-Object -Property @{ Expression = 'Connected'; Descending = $true }, 'Name')
    ConvertTo-JsonArray $devices
}

function Get-AvailableBluetoothDevices {
    # Nearby devices that are not paired yet.
    $selector = [Windows.Devices.Bluetooth.BluetoothDevice]::GetDeviceSelectorFromPairingState($false)
    $infos = Await ([Windows.Devices.Enumeration.DeviceInformation]::FindAllAsync($selector)) ([Windows.Devices.Enumeration.DeviceInformationCollection])

    $devices = foreach ($info in $infos) {
        [pscustomobject]@{
            Id      = $info.Id
            Name    = Format-DeviceName $info.Name
            Paired  = $false
            CanPair = [bool]$info.Pairing.CanPair
        }
    }

    $devices = @($devices | Sort-Object -Property 'Name')
    ConvertTo-JsonArray $devices
}

function Pair-BluetoothDevice {
    param([string]$DeviceId)

    if ([string]::IsNullOrWhiteSpace($DeviceId)) {
        throw 'Device id is required'
    }

    $name = 'Bluetooth device'
    try {
        $info = Await ([Windows.Devices.Enumeration.DeviceInformation]::CreateFromIdAsync($DeviceId)) ([Windows.Devices.Enumeration.DeviceInformation])
        if (-not $info) {
            return [pscustomobject]@{ status = 'NotFound'; paired = $false; name = $name }
        }

        $name = Format-DeviceName $info.Name
        $result = Await ($info.Pairing.PairAsync()) ([Windows.Devices.Enumeration.DevicePairingResult])
        $status = $result.Status.ToString()
    } catch {
        return [pscustomobject]@{ status = 'Error'; paired = $false; name = $name }
    }

    Start-Sleep -Milliseconds 500

    $paired = $false
    try {
        $fresh = Await ([Windows.Devices.Enumeration.DeviceInformation]::CreateFromIdAsync($DeviceId)) ([Windows.Devices.Enumeration.DeviceInformation])
        if ($fresh) {
            $paired = $fresh.Pairing.IsPaired
        }
    } catch {
        # Ignore: the device may disappear right after pairing.
    }

    [pscustomobject]@{
        status = $status
        paired = [bool]$paired
        name   = $name
    }
}

switch ($Mode) {
    'state' {
        Get-BluetoothState | ConvertTo-Json -Compress
    }
    'toggle' {
        $current = Get-BluetoothState
        if (-not $current.present) {
            throw 'Bluetooth adapter not present'
        }
        Set-BluetoothState -Enable (-not $current.enabled)
        Get-BluetoothState | ConvertTo-Json -Compress
    }
    'devices' {
        Get-BluetoothDevices
    }
    'available' {
        Get-AvailableBluetoothDevices
    }
    'pair' {
        Pair-BluetoothDevice -DeviceId $Id | ConvertTo-Json -Compress
    }
}
