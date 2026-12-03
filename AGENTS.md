# AGENTS.md

## Project scope
- Canopy is a Zebar v3 widget pack for GlazeWM on Windows (Everforest-styled top bar + popup widgets). Source of truth: `README.md`, `zpack.json`, `TODO.md` (roadmap only; unchecked items are not implemented).
- No package manager, build, lint, or automated test setup. Files are static `*.html`/`styles.css` plus small PowerShell/VBS helpers; verify changes by reloading Zebar and running the manual smoke checklist in `README.md`.
- `test/` is a generated React/buildless sample, not a project test suite.

## Structure and runtime
- `zpack.json` defines widgets, presets, caching, `includeFiles`, and per-widget `privileges.shellCommands`. Widget HTML paths/presets here are the runtime contract; keep names/paths in sync with code and GlazeWM bindings.
- `bar.html` is the main docked bar; popup widgets are `home-menu.html`, `calendar.html`, `gpu-tooltip.html`, `power-menu.html`, `keybindings.html`. Shared styling lives in `styles.css`.
- Widget scripts are inline ES modules importing `zebar` from `https://esm.sh/zebar@3.0` (and React only in `test/index.html`). There is no bundler/transpile pipeline.
- Bar↔popup coordination uses `BroadcastChannel` names like `canopy-home-menu`, `canopy-calendar`, `canopy-gpu-tooltip`, `canopy-power-menu`. The toggle protocol expects request IDs with `toggle`/`toggle-ack`/`toggle-result`; some widgets also handle `cancel-blur-close`, `query`/`state`, or tooltip `show`/`hide`.

## Windows/Zebar gotchas
- After changing `zpack.json`, widget files, or shell permissions, fully exit and reopen Zebar; Zebar reloads pack config on restart.
- Shell commands run through Zebar privileges and are allowlisted by exact program + `argsRegex`. When adding/changing a command, update the matching widget privilege in `zpack.json`; keep allowlists narrow.
- `bar.html` runs `gpu-metrics.ps1` via `zebar.shellExec('powershell.exe', ...)` in `adapters`/`usage` modes; script outputs compact JSON and uses DXGI/perf counters. Keep its CLI/output shape compatible with the bar.
- `keybindings.html` reads `%USERPROFILE%\.glzr\glazewm\config.yaml` through an allowlisted PowerShell command and caches parsed bindings in `localStorage`. It describes GlazeWM commands; do not execute config commands.
- `toggle-keybindings.vbs`/`toggle-keybindings.ps1` are for the GlazeWM `Win+K` binding (`shell-exec ...toggle-keybindings.vbs`); they toggle the existing Keybindings widget or start the `Keybindings` preset. Preserve the mutex/window-title behavior to avoid duplicate widgets.
- Power menu actions are fixed Windows commands with in-menu confirmation for dangerous actions; account/profile data is local only. Preserve least-privilege shell permissions and confirmation behavior.
