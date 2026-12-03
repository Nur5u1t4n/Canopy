<#
Bluetooth management script for Canopy bar
Modes: state, toggle, devices

Uses the WinRT Radio API (Windows.Devices.Radios), the same mechanism the
Windows Settings Bluetooth toggle uses. This actually turns the radio on/off
and works from a normal, non-elevated process.
#>

param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('state', 'toggle', 'devices')]
    [string]$Mode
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

function Get-BluetoothDevices {
    [Windows.Devices.Enumeration.DeviceInformation, Windows.Devices.Enumeration, ContentType=WindowsRuntime] | Out-Null
    [Windows.Devices.Bluetooth.BluetoothDevice, Windows.Devices.Bluetooth, ContentType=WindowsRuntime] | Out-Null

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

        $name = $info.Name
        if ([string]::IsNullOrWhiteSpace($name)) {
            $name = 'Bluetooth device'
        }

        [pscustomobject]@{
            Id        = $info.Id
            Name      = $name
            Paired    = $true
            Connected = [bool]$connected
        }
    }

    $devices = @($devices | Sort-Object -Property @{ Expression = 'Connected'; Descending = $true }, 'Name')

    if ($devices.Count -eq 0) {
        return '[]'
    }

    ConvertTo-Json -InputObject $devices -Compress -Depth 4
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
}
