# Canopy

A minimal Zebar bar and power menu, styled with the dark Everforest palette.
The bar shows GlazeWM workspaces, CPU and memory usage, and the current date
and time. Its power menu opens from the right edge, shows the current Windows
account, and provides lock, sleep, hibernate, sign-out, restart, and shutdown
actions.
The menu closes when it loses focus, such as when you click the desktop or
another application.

## Install

This folder is a Zebar widget pack. Keep it one level below
`%USERPROFILE%\.glzr\zebar` so Zebar can discover `zpack.json`. Open Zebar's
GUI, select **My widgets**, then start **Canopy Bar** and optionally enable
**Run on startup**.

The workspace buttons require GlazeWM to be running with its Zebar provider
available. CPU, memory, and clock are provided by Zebar.

The power menu uses Zebar's per-widget shell-command permissions to run a
fixed allowlist of Windows actions. Restart, shutdown, hibernate, and sign-out
require an in-menu confirmation. The full name, administrator group status,
and any locally cached account picture are read from Windows; if no picture is
available in the local account-picture cache, the menu shows the user's
initials instead. This data is not sent to a service.

After adding or changing widgets or shell permissions in `zpack.json`, fully
exit and reopen Zebar so it reloads the pack configuration.
