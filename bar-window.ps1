<#
Window tweaks for the Canopy bar.

Modes:
    no-activate - add WS_EX_NOACTIVATE to the bar window(s) so clicking the
                  bar does not steal focus from the active application.

The target windows are found by the Zebar process that started this script
and by the window-title suffix passed via the CANOPY_BAR_TITLE_SUFFIX
environment variable (e.g. " / Canopy Bar").
#>

param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('no-activate')]
    [string]$Mode
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$logPath = Join-Path $env:TEMP 'canopy-bar-window.log'

function Write-Log {
    param([string]$Message)

    try {
        Add-Content -LiteralPath $logPath -Value (
            '{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'), $Message
        ) -ErrorAction SilentlyContinue
    } catch {
        # Logging must never break the window tweak.
    }
}

$titleSuffix = $env:CANOPY_BAR_TITLE_SUFFIX
if ([string]::IsNullOrWhiteSpace($titleSuffix)) {
    $titleSuffix = ' / Canopy Bar'
}

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class CanopyBarWindow {
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool EnumWindows(
        EnumWindowsProc callback,
        IntPtr lParam
    );

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(
        IntPtr hWnd,
        out uint processId
    );

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowText(
        IntPtr hWnd,
        StringBuilder text,
        int maxCount
    );

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    public static extern IntPtr GetWindowLongPtr(IntPtr hWnd, int nIndex);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")]
    public static extern IntPtr SetWindowLongPtr(
        IntPtr hWnd,
        int nIndex,
        IntPtr dwNewLong
    );

    public const int GWL_EXSTYLE = -20;
    public const long WS_EX_NOACTIVATE = 0x08000000L;

    public static long[] AddNoActivateToProcess(
        uint processId,
        string titleSuffix
    ) {
        List<IntPtr> matches = new List<IntPtr>();

        EnumWindows(delegate(IntPtr hWnd, IntPtr lParam) {
            if (!IsWindowVisible(hWnd)) return true;

            uint pid;
            GetWindowThreadProcessId(hWnd, out pid);
            if (pid != processId) return true;

            StringBuilder title = new StringBuilder(512);
            GetWindowText(hWnd, title, title.Capacity);
            if (!title.ToString().EndsWith(
                titleSuffix,
                StringComparison.Ordinal
            )) {
                return true;
            }

            long style = GetWindowLongPtr(hWnd, GWL_EXSTYLE).ToInt64();
            if ((style & WS_EX_NOACTIVATE) == 0) {
                SetWindowLongPtr(
                    hWnd,
                    GWL_EXSTYLE,
                    new IntPtr(style | WS_EX_NOACTIVATE)
                );
            }

            matches.Add(hWnd);
            return true;
        }, IntPtr.Zero);

        long[] handles = new long[matches.Count];
        for (int i = 0; i < matches.Count; i++) {
            handles[i] = matches[i].ToInt64();
        }

        return handles;
    }
}
'@

$parentProcessId = (Get-CimInstance Win32_Process -Filter "ProcessId=$PID").ParentProcessId
$parentProcess = Get-Process -Id $parentProcessId -ErrorAction SilentlyContinue
if (-not $parentProcess -or $parentProcess.ProcessName -notlike 'zebar*') {
    Write-Log "rejected (not started by Zebar)"
    throw 'The script must be started by the Canopy bar.'
}

$handles = @(
    [CanopyBarWindow]::AddNoActivateToProcess(
        [uint32]$parentProcess.Id,
        $titleSuffix
    )
)

Write-Log (
    "process=$($parentProcess.Id) suffix='$titleSuffix' " +
    "windows=$($handles.Count)"
)

[pscustomobject]@{
    windows = $handles.Count
    handles = $handles
} | ConvertTo-Json -Compress
