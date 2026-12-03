$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

try {
  $devices = @(
    Get-PnpDevice -Class Bluetooth -PresentOnly -ErrorAction Stop |
      Where-Object { $_.FriendlyName -match 'Bluetooth' }
  )
  $enabled = @($devices | Where-Object { $_.Status -eq 'OK' }).Count -gt 0

  [pscustomobject]@{
    available = $true
    present = $devices.Count -gt 0
    enabled = $enabled
  } | ConvertTo-Json -Compress
} catch {
  [pscustomobject]@{
    available = $false
    present = $false
    enabled = $false
  } | ConvertTo-Json -Compress
}
