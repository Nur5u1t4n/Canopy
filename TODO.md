# Canopy — TODO & Roadmap

> Working roadmap for the evolution of Canopy. This document records the agreed direction and planned work; items are not implemented unless checked.

## Product direction

Canopy should evolve from a personal Zebar widget pack into a **modular Windows desktop panel**. The panel should remain lightweight and let each user enable only the features they need.

- **Canopy Core** provides the panel foundation, settings, configuration and module lifecycle.
- **Built-in plugins** provide optional features such as Home Menu, Calendar, Power Menu and system metrics.
- **Community plugins** may be considered after the built-in plugin architecture is stable.

Keep Canopy focused on the panel and its integration with the desktop. Do not duplicate other applications unnecessarily (for example, use an existing launcher rather than building a Canopy launcher without a clear unmet need).

## Roadmap

### 1. Define modular architecture

- [ ] Audit current Zebar widgets and identify Core responsibilities versus optional modules.
- [ ] Define a stable module ID, display name, description and default enabled state for each built-in module.
- [ ] Decide how module configuration is stored and validated.
- [ ] Define module lifecycle: enabled, disabled, reload behavior and error handling.
- [ ] Ensure one failing module does not prevent the rest of the panel from working.

### 2. Built-in module settings

- [x] Add a Canopy Settings entry/button to the panel.
- [x] Create a Modules settings page with enable/disable toggles for currently supported controls (CPU, RAM, GPU, keyboard layout, media and Bluetooth).
- [ ] Initially support toggling built-in modules:
  - [ ] Workspaces
  - [ ] Clock / Date
  - [ ] System Monitor (CPU / RAM)
  - [ ] GPU Monitor
  - [ ] Media Controls
  - [ ] Calendar
  - [ ] Home Menu
  - [ ] Power Menu
  - [ ] Reminder (future plugin)
  - [ ] System Indicators (future plugin)
- [x] Hide disabled modules from the panel.
- [x] Add a configurable Home Menu folder list with custom Windows paths.
- [x] Allow the visible workspace count to be configured from 1 to 7.
- [ ] Persist settings across Zebar and Windows restarts.
- [ ] Make sure disabled modules do not continue polling, running background processes or consuming unnecessary resources.

### 3. Panel layout and appearance

- [ ] Allow enabled modules to be arranged in left, center and right panel areas.
- [ ] Define a predictable ordering mechanism for modules.
- [ ] Keep styling consistent with Canopy's Everforest theme.
- [ ] Consider per-module settings without making the Core settings interface complicated.

### 4. Reminder plugin

Create **Canopy Reminder** as an independent optional module, not hard-coded into the Core panel.

MVP requirements:

- [ ] Click the Reminder panel item to open a compact Quick Add window.
- [ ] Quick Add includes reminder text, date and time; focus the text field on open.
- [ ] Enter saves; Escape cancels.
- [ ] Provide a few quick time presets (e.g. 5, 15, 30 minutes and 1 hour).
- [ ] Store reminders locally and persist them across restarts.
- [ ] Show a Windows notification at the scheduled time.
- [ ] Allow marking as done and snoozing.
- [ ] Support launching Quick Add through a command-line argument, e.g. `--quick-add`, so Zebar can invoke it.
- [ ] Prevent multiple application instances; a second invocation should send its command to the existing instance.
- [ ] Recover scheduled reminders after reboot or waking from sleep; handle missed reminders sensibly.
- [ ] Use an event-driven timer/scheduler; do not use a tight loop or frequent polling.
- [ ] Keep the UI compact, native-feeling and consistent with Canopy.

The Reminder MVP should remain local-only and should not include accounts, cloud sync, collaboration or a full task/calendar system.

### 5. Plugin ecosystem (later)

- [ ] After built-in modules are stable, evaluate a manifest format for third-party plugins.
- [ ] Specify plugin versioning, dependencies, settings and permissions.
- [ ] Define a safe installation, update and removal workflow.
- [ ] Do not execute arbitrary plugin code or grant shell permissions by default.
- [ ] Keep this out of the initial modularization milestone unless a concrete need emerges.

## Design and engineering principles

- **Lightweight:** disabled modules should not run or poll in the background.
- **Independent:** optional modules should not be required for Core startup.
- **Fault-tolerant:** a plugin error should not crash the whole panel.
- **Local-first:** settings and reminder data remain on the user's machine.
- **Least privilege:** shell commands and power actions must use explicit, narrow permissions and confirmation where appropriate.
- **Incremental:** first modularize existing widgets; do not rewrite the whole project or add features before the architecture is clear.

## MVP acceptance criteria for modular Canopy

- [ ] A user can enable or disable each built-in module in Settings.
- [ ] The selected configuration survives restart.
- [ ] Disabled modules disappear from the panel and do not perform background work.
- [ ] Existing enabled Canopy features continue to work.
- [ ] A module failure is isolated and reported without taking down the entire panel.
- [ ] Canopy remains compatible with the current GlazeWM + Zebar setup.

## Notes

- Canopy Settings 2.0 now has General, Modules, Appearance, Performance and About sections. Appearance currently documents the active Everforest Dark palette; custom theme editing is not implemented yet.

- Canopy is currently a Zebar widget pack; the modular architecture described here is a future direction, not an existing feature.
- Prefer existing tools for general-purpose functions when they already meet the user's needs. Build a Canopy-specific plugin only when it adds meaningful integration or solves a clear gap.

- [x] Add enable/disable controls for Home Menu, Calendar, GPU Tooltip, Volume OSD, Bluetooth Menu and Power Menu in Canopy Settings.


## Recent implementation

- [x] Add the project author to About.
- [x] Replace the Home Menu ellipsis with a Canopy tree icon.
- [x] Add standard-folder visibility controls and custom folder entries to Home Menu settings.
- [x] Limit the Home Menu folder list to 12 entries and show the current count in Settings.
- [x] Keep the focused workspace visible when the configured workspace count excludes it.
