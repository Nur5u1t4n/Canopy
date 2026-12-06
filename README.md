# Canopy

A minimal Zebar bar and power menu, styled with the dark Everforest palette.
The bar shows GlazeWM workspaces, the active keyboard layout, CPU, memory,
integrated and discrete GPU usage, and the current Russian-localized date and
time. Its power menu opens
from the right edge, shows the current Windows
account, and provides lock, sleep, hibernate, sign-out, restart, and shutdown
actions. Media controls show the active track, artist, album, subtitle, album
track position, and playback progress, provide previous, play/pause, and next
actions for Windows media sessions, and show artwork when the Zebar media
provider exposes it. The home menu on the left opens common user folders. Its folder list is
customizable in Settings: standard folders can be hidden, and custom absolute
Windows folder paths can be added, up to 12 folders in total. The home-folder shortcut is labelled with
the current Windows login name. Workspace buttons can be limited to 1–7 visible
items; the focused workspace remains visible even when it falls outside the
configured first group.
The Bluetooth tray icon on the right turns the radio on and off and opens a
menu that lists the paired devices. The settings button opens a menu that
toggles the layout badge, media controls, and CPU, memory, GPU, and Bluetooth
tray items, configures Home Menu folders and the visible workspace count, and
sets how often GPU and Bluetooth are polled.
The bar reserves the top edge so maximized windows do not cover it.
The popup menus stay warm in the background and close when they lose focus,
such as when you click the desktop or another application.

## Install

This folder is a Zebar widget pack. Keep it one level below
`%USERPROFILE%\.glzr\zebar` so Zebar can discover `zpack.json`. Open Zebar's
GUI, select **My widgets**, then start **Canopy Bar** and optionally enable
**Run on startup**.

Canopy does not register any keyboard shortcuts. The home menu, calendar,
settings, power menu, and Bluetooth menu open from their buttons on the bar.
The bar itself never takes focus, so clicking its buttons leaves the active
application and its input language untouched. The bar starts each popup once
and keeps it warm, so opening it never rebuilds the window.

The workspace buttons require GlazeWM to be running with its Zebar provider
available. CPU, memory, and clock are provided by Zebar.
Media controls use Zebar's Windows media provider and do not require additional
shell-command permissions. Available controls depend on the active media session.
Clicking the keyboard-layout badge switches the active window to the next
installed layout through a local helper that runs while the Canopy Bar is open.

The power menu uses Zebar's per-widget shell-command permissions to run a
fixed allowlist of Windows actions. Restart, shutdown, hibernate, and sign-out
require an in-menu confirmation. The full name, membership in the Windows
Administrators group, and account picture are read locally; the administrator
label describes the account group, not whether Zebar is currently elevated.
If no account picture is available, the menu shows the user's initials.
This data is not sent to a service.


After adding or changing widgets or shell permissions in `zpack.json`, fully
exit and reopen Zebar so it reloads the pack configuration.

## Wi-Fi

The Wi-Fi tray indicator is read independently from Zebar's network provider.
The bar polls `wifi.ps1` every five seconds. The helper identifies physical
wireless adapters through Windows network adapter metadata, then matches an
active adapter to `Get-NetConnectionProfile` by interface index. A matching
connection profile means Wi-Fi is connected; its name is shown when available.
A missing SSID does not turn a connected state into a disconnected state.

The indicator distinguishes connected, disconnected, disabled, missing-adapter,
and data-error states. VPN and virtual adapters are not used as the Wi-Fi source
of truth. Signal strength is intentionally omitted until it can be obtained from
a stable, locale-independent Windows API.

The helper is invoked as:

```powershell
& (Join-Path $env:USERPROFILE '.glzr\zebar\Canopy\wifi.ps1') -Mode state
```

It prints one compact JSON object to stdout. The Canopy Bar privilege in
`zpack.json` allows only this exact script and `state` mode.

## Bluetooth

The bar shows a Bluetooth tray icon (`bar.html`): it turns green when the radio
is on and muted when it is off, and its tooltip reads "Bluetooth: включён",
"Bluetooth: выключен", or "Bluetooth: адаптер не найден" when no radio exists.
Clicking the icon opens the **Bluetooth Menu** popup (`bluetooth-menu.html`),
which shows the current state, a toggle, and two device sections:

- **Мои устройства** — the paired devices. Each row shows *Подключено* (green) or
  *Спарено* (aqua). Clicking a paired but disconnected row opens the Windows
  settings page, because Windows does not let a script connect an
  already-paired device (in particular audio devices) — only Settings can.
- **Доступные** — nearby devices that are not paired yet. The **Сканировать**
  button runs a fresh scan, and each row has a **Сопрячь** button that pairs the
  device from the panel.

A settings button opens the Windows Bluetooth settings page.

### How the toggle works

The toggle drives the real Windows Bluetooth radio through the **WinRT Radio
API** (`Windows.Devices.Radios.Radio`) — the same mechanism the Windows Settings
toggle uses. `bluetooth.ps1` calls `Radio.SetStateAsync(On | Off)`; Windows
returns `RadioAccessStatus.Allowed`, and `Radio.State` then reflects the new
value.

This replaced an earlier registry/PnP approach that did not work:

- Writing `DisableRadio` under
  `HKLM:\SYSTEM\CurrentControlSet\Enum\<InstanceId>\Device Parameters` is a
  no-op, and restarting the `bthserv` service does not change the radio either.
- `Get-PnpDevice -Class Bluetooth -Status OK` is not a valid on/off probe: the
  adapter keeps `Status = OK` in Device Manager even while the radio reports
  `State = Off`. `Radio.State` is the only reliable source of truth.

No elevation is required. `SetStateAsync` returns `Allowed` and flips the radio
from a normal, non-elevated process (verified with a restricted-token run), so
Zebar does **not** need to run as administrator for this to work.

### The script

`bluetooth.ps1` is invoked as:

```
& (Join-Path $env:USERPROFILE '.glzr\zebar\Canopy\bluetooth.ps1') -Mode <mode>
& (Join-Path $env:USERPROFILE '.glzr\zebar\Canopy\bluetooth.ps1') -Mode pair -Id '<device id>'
```

It supports five modes and prints compact JSON on stdout:

| Mode | Output |
| --- | --- |
| `state` | `{"enabled":true,"present":true}` |
| `toggle` | flips the radio, then prints the new `state` |
| `devices` | a JSON array of paired devices, or `[]` |
| `available` | a JSON array of nearby unpaired devices, or `[]` |
| `pair` | pairs the device given by `-Id`, then prints `{"status":"<PairingStatus>","paired":true,"name":"Device name"}` |

`present` is `false` when no Bluetooth radio exists. Each paired device entry is:

```json
{ "Id": "<device id>", "Name": "Device name", "Paired": true, "Connected": false }
```

Each available device entry is:

```json
{ "Id": "<device id>", "Name": "Device name", "Paired": false, "CanPair": true }
```

`devices` and `available` return `[]` when nothing matches; an empty list is a
normal state, not an error. Enumeration uses
`BluetoothDevice.GetDeviceSelectorFromPairingState($true | $false)` through WinRT,
so `devices` returns only paired devices and `available` only unpaired ones. Both
are queried only while the radio is on (with the radio off WinRT returns `[]`).

`pair` resolves the id with `DeviceInformation.CreateFromIdAsync`, calls
`DeviceInformationPairing.PairAsync`, and reports the resulting
`DevicePairingResult.Status` (for example `Paired` or `Failed`). Only pairing is
possible from a script; connecting an already-paired device is not exposed by
Windows and stays in Settings.

The script must stay ASCII-only and be saved without a BOM: Windows PowerShell
5.1 reads `.ps1` files using the system ANSI code page, so a non-ASCII string
literal breaks parsing with an `UnexpectedToken` error.

### Permissions

The Bluetooth privileges in `zpack.json` are deliberately narrow:

- **Canopy Bar** may run `bluetooth.ps1` in `state` and `toggle` modes.
- **Bluetooth Menu** may also run it in `devices`, `available`, and `pair` modes
  (the `pair` form additionally allows a single `-Id '<device id>'` argument
  restricted to id-safe characters), and may run
  `Start-Process 'ms-settings:bluetooth'` to open the Windows settings page.

The bar and the menu coordinate over the `canopy-bluetooth`
`BroadcastChannel` using the shared `toggle`/`toggle-ack`/`toggle-result`
protocol, and the menu closes on Escape or when it loses focus.

## Manual smoke test

Run these checks after changing Canopy or Zebar settings:

- [ ] Zebar loads the Canopy Bar and displays workspaces, CPU, memory, and time.
- [ ] The power menu opens, toggles, closes with Escape, and closes on blur.
- [ ] Repeated clicks do not create duplicate power-menu windows.
- [ ] The date is centered and opens a calendar with working month navigation.
- [ ] Starting media in a supported Windows app shows its title and artist.
- [ ] Album, subtitle, track position, and playback progress appear when provided by the media session.
- [ ] Media artwork is displayed when available from the Zebar media provider.
- [ ] Previous, play/pause, and next work when supported by the media session.
- [ ] Integrated and discrete GPU usage appear separately and match their adapter names.
- [ ] The keyboard-layout badge shows the active layout (`EN`, `RU`, …) and updates when the Windows input language changes; clicking it switches the active window to the next installed layout.
- [ ] Clicking any bar button does not move focus away from the active application.
- [ ] GPU hover details use the Everforest tooltip style and close when the pointer leaves.
- [ ] The compact tray beside the power button shows Wi-Fi, Bluetooth, sound, microphone, and battery icons without pushing the sensor metrics off the bar; the battery icon is hidden on systems without a battery.
- [ ] Tray tooltips show the connected Wi-Fi SSID/signal, Bluetooth state, volume or mute state, and battery percentage when available.
- [ ] The Bluetooth tray icon turns the radio on and off, matching the Windows Settings toggle.
- [ ] The Bluetooth menu shows the current state, lists paired devices with their connection status, scans for available devices, pairs one from the panel, and its settings button opens Windows Bluetooth settings.
- [ ] The settings button opens the settings menu; toggling GPU, CPU, memory, keyboard layout, media, or Bluetooth hides or restores the matching bar item immediately, and changing the GPU or Bluetooth interval takes effect without a restart.
- [ ] Reset in the settings menu restores the default visibility and intervals.
- [ ] The battery icon shows the current charge percentage beside it.
- [ ] Clicking the sound icon toggles mute; scrolling the wheel over it raises or lowers the volume and shows a small volume OSD under the bar. The OSD stays open while hovered; its bar supports click and drag, its speaker button toggles mute, and it hides shortly after the pointer leaves. The tray icon switches to a slashed speaker when muted.
- [ ] The home menu opens and its folder shortcuts open the expected locations.
- [ ] Home Menu settings can hide and restore standard folders, add a custom absolute Windows path, and remove a custom entry.
- [ ] Home Menu folder settings persist after restarting Zebar.
- [ ] Home Menu height follows the enabled folder count, shows a compact empty state, and scrolls when the list exceeds its maximum height.
- [ ] The workspace count setting displays between one and seven workspaces, while keeping the focused workspace visible.
- [ ] No Canopy keyboard shortcuts are registered; the popups open only from their bar buttons.
- [ ] The left side of the bar shows only the home-menu button; there is no keyboard-reference button.
- [ ] Maximized windows leave the Canopy Bar visible at the top edge.
- [ ] The account name and picture load, or initials appear as a fallback.
- [ ] Lock works; hibernate, sign-out, restart, and shutdown show confirmation.
- [ ] Test sleep and other power actions only after saving open work.
