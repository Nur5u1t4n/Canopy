$ErrorActionPreference = 'Stop'

$mutex = [System.Threading.Mutex]::new($false, 'Local\CanopyKeybindingsToggle')
if (-not $mutex.WaitOne(0)) {
  $mutex.Dispose()
  return
}

try {
  $widget = Get-Process -Name 'zebar' -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowTitle -eq 'Zebar - Canopy / Keybindings' } |
    Select-Object -First 1

  if ($widget) {
    if (-not $widget.CloseMainWindow()) {
      throw 'Windows rejected the request to close the Keybindings widget.'
    }
  } else {
    $zebar = Get-Command 'zebar.exe' -ErrorAction Stop
    & $zebar.Source start-widget-preset --pack Canopy --widget-name Keybindings --preset Keybindings
    if ($LASTEXITCODE -ne 0) {
      throw "Zebar exited with code $LASTEXITCODE while opening Keybindings."
    }
  }

} finally {
  $mutex.ReleaseMutex()
  $mutex.Dispose()
}
