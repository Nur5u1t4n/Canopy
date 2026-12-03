# Canopy

A minimal Zebar bar and power menu, styled with the dark Everforest palette.
The bar shows GlazeWM workspaces, CPU, memory, integrated and discrete GPU
usage, and the current Russian-localized date and time. Its power menu opens
from the right edge, shows the current Windows
account, and provides lock, sleep, hibernate, sign-out, restart, and shutdown
actions. Media controls show the active track, artist, album, subtitle, album
track position, and playback progress, provide previous, play/pause, and next
actions for Windows media sessions, and show artwork when the Zebar media
provider exposes it. The home menu on the left opens common user folders.
Its home-folder shortcut is labelled with the current Windows login name.
The Keybindings widget opens from `Win+K`, reads the active GlazeWM
configuration, and provides searchable categories with styled keycaps.
The bar reserves the top edge so maximized windows do not cover it.
The menu closes when it loses focus, such as when you click the desktop or
another application.

## Install

This folder is a Zebar widget pack. Keep it one level below
`%USERPROFILE%\.glzr\zebar` so Zebar can discover `zpack.json`. Open Zebar's
GUI, select **My widgets**, then start **Canopy Bar** and optionally enable
**Run on startup**.

To toggle the Keybindings widget with `Win+K`, add this binding under
`keybindings:` in GlazeWM's `config.yaml`:

```yaml
  - commands: ['shell-exec wscript.exe //B //NoLogo "%USERPROFILE%\.glzr\zebar\Canopy\toggle-keybindings.vbs"']
    bindings: ['lwin+k']
```

Windows Script Host starts the hidden PowerShell toggle only when the shortcut
is pressed; neither script stays running in the background. The widget caches
parsed shortcuts locally for faster display, then refreshes them from GlazeWM's
config.

The workspace buttons require GlazeWM to be running with its Zebar provider
available. CPU, memory, and clock are provided by Zebar.
Media controls use Zebar's Windows media provider and do not require additional
shell-command permissions. Available controls depend on the active media session.

The power menu uses Zebar's per-widget shell-command permissions to run a
fixed allowlist of Windows actions. Restart, shutdown, hibernate, and sign-out
require an in-menu confirmation. The full name, membership in the Windows
Administrators group, and account picture are read locally; the administrator
label describes the account group, not whether Zebar is currently elevated.
If no account picture is available, the menu shows the user's initials.
This data is not sent to a service.
The Keybindings widget has permission only to read
`%USERPROFILE%\.glzr\glazewm\config.yaml`; it does not execute commands from
that file.

After adding or changing widgets or shell permissions in `zpack.json`, fully
exit and reopen Zebar so it reloads the pack configuration.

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
- [ ] GPU hover details use the Everforest tooltip style and close when the pointer leaves.
- [ ] The compact tray beside the power button shows Wi-Fi, Bluetooth, sound, microphone, and battery icons without pushing the sensor metrics off the bar; the battery icon is hidden on systems without a battery.
- [ ] Tray tooltips show the connected Wi-Fi SSID/signal, Bluetooth state, volume or mute state, and battery percentage when available.
- [ ] The battery icon shows the current charge percentage beside it.
- [ ] Clicking the sound icon toggles mute; scrolling the wheel over it raises or lowers the volume and shows a small volume OSD under the bar. The OSD stays open while hovered; its bar supports click and drag, its speaker button toggles mute, and it hides shortly after the pointer leaves. The tray icon switches to a slashed speaker when muted.
- [ ] The home menu opens and its folder shortcuts open the expected locations.
- [ ] `Win+K` opens the Keybindings widget, which filters shortcuts and closes with Escape, its close button, or on blur.
- [ ] Keybindings reflect changes to the GlazeWM configuration after reopening the widget.
- [ ] Maximized windows leave the Canopy Bar visible at the top edge.
- [ ] The account name and picture load, or initials appear as a fallback.
- [ ] Lock works; hibernate, sign-out, restart, and shutdown show confirmation.
- [ ] Test sleep and other power actions only after saving open work.
