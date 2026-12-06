# Canopy

**[Русская версия документации](README.ru.md)**

> **Project status: FROZEN — no further development is currently planned.**
>
> Canopy is preserved as a record of an experimental Windows desktop panel built with Zebar and GlazeWM. The project is not actively maintained. No new features, compatibility updates, bug fixes, or support are planned. The repository is kept for reference; use it at your own risk.

Canopy is a personal, Everforest Dark–inspired desktop bar and widget pack for Windows. It started as a lightweight top bar and grew to include popup menus, system indicators, media controls, and local Windows integrations.

The project reached a useful feature set, but repeated regressions between otherwise unrelated windows and widgets made further development difficult to maintain safely. The decision to freeze the project was made because the existing architecture and runtime did not provide enough isolation between components.

## Preview

![Canopy desktop panel preview](resources/screenshots/panel.png)

More screenshots:

| Home Menu | Calendar |
| --- | --- |
| ![Home Menu](resources/screenshots/home-menu.png) | ![Calendar](resources/screenshots/calendar.png) |

| Power Menu | Settings |
| --- | --- |
| ![Power Menu](resources/screenshots/power-menu.png) | ![Settings](resources/screenshots/settings-menu.png) |

## Project status and support

- **Status:** Frozen / On hold indefinitely.
- **Development:** No further development is currently planned.
- **Maintenance:** No active maintenance or compatibility guarantees.
- **Issues and pull requests:** They may remain unanswered or unmerged.
- **Releases:** No release schedule or packaged installer is provided.
- **Recommended use:** Treat this repository as an experimental reference, not as a maintained desktop environment component.

The latest project state is preserved on the `develop` branch. It represents the last working project snapshot used during development. The current runtime was manually checked on the author's Windows setup after a full Zebar restart, but this does not guarantee that every feature works on other machines or configurations.

## Features

The last developed version included the following components:

### Main bar

- Everforest Dark visual style with a compact, 40-pixel top bar.
- GlazeWM workspace indicators.
- Date and time with Russian-localized display.
- CPU and memory usage.
- Separate integrated and discrete GPU metrics.
- Keyboard layout indicator with a click action to switch the active window to the next installed layout.
- Media controls for supported Windows media sessions:
  - Track title, artist, album, subtitle, and track position when provided.
  - Playback progress and album artwork when available.
  - Previous, play/pause, and next actions when supported by the active session.
- Compact system tray indicators for Wi-Fi, Bluetooth, audio, microphone, and battery where available.
- The bar is configured as a docked top-edge window so maximized applications leave room for it.

### Popup windows

- **Home Menu** — shortcuts to common Windows folders, optional custom folder paths, and configurable folder visibility.
- **Calendar** — a calendar popup with month navigation.
- **Power Menu** — lock, sleep, hibernate, sign out, restart, and shutdown actions. Destructive actions require in-menu confirmation.
- **Settings** — controls for available bar items, popup modules, Home Menu folders, workspace count, and selected polling intervals.
- **Bluetooth Menu** — radio state, paired-device list, nearby-device scan, pairing, and a shortcut to Windows Bluetooth settings.
- **GPU Tooltip** — a compact GPU usage detail window.
- **Volume OSD** — volume and mute controls with a compact on-screen display.

The exact availability and behavior of individual features depend on Windows, hardware, installed devices, and the data exposed by Zebar providers.

## Technology

Canopy is a **Zebar v3 widget pack**, not a standalone Windows application.

| Area | Implementation |
| --- | --- |
| Widget runtime | [Zebar](https://github.com/glzr-io/zebar) v3 |
| Window manager integration | [GlazeWM](https://github.com/glzr-io/glazewm) |
| UI | HTML, CSS, and JavaScript ES modules |
| Widget API | Zebar API, imported from `https://esm.sh/zebar@3.0` |
| Windows integration | PowerShell helper scripts and Windows APIs |
| Widget communication | `BroadcastChannel` messages |
| Visual direction | [Everforest](https://github.com/sainnhe/everforest) Dark |

There is no package manager, bundler, build pipeline, lint setup, or automated test suite. The widget files are loaded by Zebar directly.

### Repository structure

| File | Purpose |
| --- | --- |
| `zpack.json` | Widget definitions, presets, window properties, caching, and shell-command permissions. |
| `bar.html` | Main bar UI, providers, system indicators, and popup coordination. |
| `home-menu.html` | Home Menu popup. |
| `calendar.html` | Calendar popup. |
| `power-menu.html` | Power Menu popup. |
| `settings.html` | Settings popup. |
| `bluetooth-menu.html` | Bluetooth device and radio controls. |
| `gpu-tooltip.html` | GPU detail tooltip window. |
| `volume-osd.html` | Volume on-screen display. |
| `styles.css` | Shared visual styles. |
| `*.ps1` | Windows helper scripts for Wi-Fi, Bluetooth, GPU metrics, keyboard layout, and window behavior. |
| `TODO.md` | Historical development roadmap; it is not an active commitment to continue development. |
| `AGENTS.md` | Development notes and runtime constraints. |

## Requirements and environment

Canopy was developed for Windows using:

- Windows 11.
- Zebar v3.
- GlazeWM for workspace integration.
- PowerShell for local helper scripts.

The workspace indicators require GlazeWM and its Zebar provider. Other indicators depend on the corresponding Windows hardware, services, and Zebar providers.

This project was developed and tested primarily in one personal Windows environment. It has not been validated as a general-purpose distribution across different Windows versions, display configurations, hardware vendors, or multi-monitor setups.

## Installation

> **Installation is not recommended for regular use.** The project is frozen, has no maintained release, and has not been validated on a broad range of systems.

If you still want to inspect or run it:

1. Install and configure Zebar v3.
2. Install GlazeWM if you want workspace indicators.
3. Clone this repository into:
   `%USERPROFILE%\.glzr\zebar\Canopy`
4. Open the Zebar GUI.
5. Go to **My widgets** and start **Canopy Bar**.
6. Review the widget permissions in `zpack.json` before running the pack.

After changing `zpack.json`, widget files, or shell-command permissions, fully exit and restart Zebar. Reloading an individual widget may not reload the pack configuration or clear the previous runtime state.

Canopy does not register its own keyboard shortcuts in the frozen version. The menus are opened from the corresponding buttons on the bar.

## Windows integrations and permissions

Canopy uses small PowerShell helpers for features that are not exposed directly by the available Zebar providers.

- **Wi-Fi:** identifies physical wireless adapters and matches active connections to Windows network connection profiles.
- **Bluetooth:** uses the WinRT Radio API to read and change radio state; WinRT device APIs enumerate paired and nearby devices and initiate pairing.
- **GPU metrics:** reads adapter and usage information using Windows graphics/performance interfaces.
- **Keyboard layout:** reads the active input layout and provides a helper for switching the active window's layout.
- **Power actions:** invokes a fixed set of Windows commands for lock, sleep, hibernate, sign out, restart, and shutdown.

Shell commands are declared per widget in `zpack.json` using explicit program and argument allowlists. These permissions should remain narrow. Review the commands and scripts yourself before running the project.

Account information used by the Power Menu is read locally. The project was designed not to send this information to an external service. This is a description of the implementation, not an independent security audit.

## Engineering challenges and known limitations

The main reason for freezing Canopy was not a lack of features. It was the difficulty of changing one part of the interface without affecting other parts of the application.

The following problems were encountered during development.

### 1. Popup windows were not sufficiently isolated

The bar and its popup windows are separate Zebar widgets, but they still depend on shared runtime behavior:

- The bar starts and toggles popup widgets.
- Widgets coordinate through named `BroadcastChannel` instances.
- Toggle requests use acknowledgement and result messages.
- Focus and blur events control popup dismissal.
- Some windows remain cached or warm in the background.

This created a lifecycle in which changes to window focus, visibility, timing, or communication could affect other menus. A component being a separate widget did not guarantee that its behavior was independent from the rest of the interface.

### 2. Tooltip experiments caused regressions in other menus

Several approaches to custom tooltips were explored.

- A shared tooltip controller and a separate tooltip window added another window lifecycle and another layer of cross-widget coordination.
- Dynamic tooltip sizing required measuring content and resizing/repositioning a native window at runtime. After this experiment was merged, Home Menu, Calendar, Settings, and Power Menu stopped working correctly in the tested runtime. The changes were reverted.
- A DOM tooltip overlay inside the bar WebView required increasing the WebView height. Although the visible bar remained 40 pixels high, the docked window became taller and Windows reserved additional work area. Maximized windows consequently started lower on the screen. This approach was rejected.
- Native WebView title tooltips were also tried. A later runtime session showed menus failing to open after that change; the tooltip changes were reverted. A full Zebar restart restored normal menu opening. The exact cause was not conclusively isolated, so this incident should not be treated as proof that native title tooltips themselves were the root cause.

These experiments showed that tooltip rendering, native window geometry, popup focus, and menu lifecycle were more tightly coupled than expected.

### 3. Dock geometry affected the Windows work area

The main bar uses Zebar's dock-to-edge behavior to keep maximized windows from covering it. This is useful, but it means the dimensions of the docked window matter to Windows.

An overlay that extends the WebView beyond the visible bar can change the reserved work area even when the extra area is transparent. The result is a desktop layout regression that is not necessarily visible when testing the bar in isolation.

### 4. Zebar configuration changes require a full restart

Changes to `zpack.json`, widget definitions, and shell permissions are not always reflected by simply reloading a widget. Cached windows and existing runtime state can make a change appear broken or partially applied.

A full exit and restart of Zebar was repeatedly necessary to verify the actual state. This made the edit–test–debug cycle slower and increased the risk of confusing stale runtime behavior with a code regression.

### 5. Focus and dismissal behavior was fragile

Popup menus need to receive input while the main bar should not steal focus from the active application. They also need to close on Escape or when focus moves elsewhere.

These requirements interact with window activation, blur events, pointer movement, and asynchronous show/hide messages. Small changes to one part of this behavior could make a menu close too early, fail to open, or interfere with another popup.

### 6. Testing was mostly manual

The repository has no automated test suite, build pipeline, or integration tests for the Zebar runtime. Static inspection and configuration parsing can catch some mistakes, but they cannot reliably verify:

- Native window focus and z-order.
- Dock reservation and maximized-window geometry.
- Popup opening, closing, and dismissal.
- Interactions between multiple cached widgets.
- Windows API behavior on different hardware and Windows configurations.

As a result, changes required repeated manual testing on the target machine. A successful check of one widget did not prove that the other windows still worked.

### 7. The architecture did not meet the intended modularity goal

The original direction was to evolve Canopy into a modular panel where optional features could be enabled or disabled independently. The existing Zebar widget pack did not provide the level of fault isolation needed for that goal.

A failure or lifecycle issue in one area could affect the main bar or unrelated popup windows. Continuing to add features without first replacing or substantially redesigning that foundation would have increased complexity and regression risk.

## Why development was frozen

Canopy reached a functional experimental state, but the cost of maintaining it became disproportionate to the value of adding more features.

The recurring pattern was:

1. Implement or adjust one feature.
2. Discover an unexpected effect on another window or on Windows desktop behavior.
3. Investigate interactions across widgets, focus events, cached windows, and configuration.
4. Revert or redesign the change.
5. Restart Zebar and repeat manual checks to establish a working state.

This was not an acceptable foundation for continued development. The project is therefore frozen rather than being extended on top of an architecture that has not demonstrated reliable component isolation.

There is no planned restart date or active roadmap. The ideas in `TODO.md` are retained as historical notes, not promises of future implementation.

## Lessons learned

The main technical lessons from this experiment:

- Design window ownership, focus, and lifecycle before adding more popup components.
- Treat docked window dimensions as part of desktop layout, not just visual styling.
- Keep tooltips and transient overlays from changing the geometry of the main dock.
- Prefer explicit, testable communication contracts between windows.
- Avoid assuming that separate widgets are automatically isolated.
- Add automated tests or a reliable runtime test harness before growing the feature set.
- Validate changes against the entire desktop experience, not only the widget being edited.
- Consider a separate UI process or a more suitable application architecture when building a full desktop panel.

## License

No license is currently included in this repository. Making the repository public does not, by itself, grant permission to reuse, modify, or redistribute the code. All rights are reserved unless permission is granted separately.

---

Canopy was a useful experiment in customizing the Windows desktop with Zebar. This repository preserves the implementation and the lessons learned from it, even though active development has stopped.
