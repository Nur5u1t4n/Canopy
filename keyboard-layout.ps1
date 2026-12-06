<#
Keyboard layout switching for the Canopy bar.

Modes:
    next - activate the next installed keyboard layout on the active window.
    start - start a short-lived local helper and print its connection details.
    serve - serve layout-switch requests until the Canopy bar exits.

Prints a JSON result to stdout, e.g.:
    { "switched": true, "layout": "ru-RU" }
    { "switched": false, "reason": "single-layout" }

The Canopy bar is a non-activating widget, so the foreground window is
normally the application the user is working in. If Zebar itself happens to
own the foreground window, the topmost other application window is used.
#>

param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('next', 'start', 'serve')]
    [string]$Mode,
    [int]$Port = 0,
    [string]$Token,
    [int]$ParentProcessId = 0
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$logPath = Join-Path $env:TEMP 'canopy-keyboard-layout.log'

function Write-Log {
    param([string]$Message)

    try {
        Add-Content -LiteralPath $logPath -Value (
            '{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'), $Message
        ) -ErrorAction SilentlyContinue
    } catch {
        # Logging must never break the switch.
    }
}

Write-Log "start pid=$PID mode=$Mode"

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;

public static class CanopyKeyboardLayout {
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT {
        public int left;
        public int top;
        public int right;
        public int bottom;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct GUITHREADINFO {
        public int cbSize;
        public int flags;
        public IntPtr hwndActive;
        public IntPtr hwndFocus;
        public IntPtr hwndCapture;
        public IntPtr hwndMenuOwner;
        public IntPtr hwndMoveSize;
        public IntPtr hwndCaret;
        public RECT rcCaret;
    }

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(
        IntPtr hWnd,
        out uint processId
    );

    [DllImport("user32.dll")]
    public static extern bool GetGUIThreadInfo(
        uint threadId,
        ref GUITHREADINFO threadInfo
    );

    [DllImport("user32.dll")]
    public static extern IntPtr GetKeyboardLayout(uint threadId);

    [DllImport("user32.dll")]
    public static extern int GetKeyboardLayoutList(
        int bufferSize,
        [Out] IntPtr[] layouts
    );

    [DllImport("user32.dll")]
    public static extern bool PostMessage(
        IntPtr hWnd,
        uint msg,
        IntPtr wParam,
        IntPtr lParam
    );

    [DllImport("user32.dll")]
    public static extern bool EnumWindows(
        EnumWindowsProc callback,
        IntPtr lParam
    );

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern int GetWindowTextLength(IntPtr hWnd);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetClassName(
        IntPtr hWnd,
        StringBuilder className,
        int maxCount
    );

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    public static extern IntPtr GetWindowLongPtr(IntPtr hWnd, int nIndex);

    public const uint WM_INPUTLANGCHANGEREQUEST = 0x0050;

    private const int GWL_EXSTYLE = -20;
    private const long WS_EX_TOOLWINDOW = 0x00000080L;
    private const long WS_EX_NOACTIVATE = 0x08000000L;

    public static IntPtr GetThreadLayout(IntPtr hWnd) {
        uint processId;
        uint threadId = GetWindowThreadProcessId(hWnd, out processId);
        return threadId == 0 ? IntPtr.Zero : GetKeyboardLayout(threadId);
    }

    public static IntPtr[] GetInstalledLayouts() {
        int count = GetKeyboardLayoutList(0, null);
        if (count <= 0) return new IntPtr[0];

        IntPtr[] layouts = new IntPtr[count];
        int actualCount = GetKeyboardLayoutList(layouts.Length, layouts);
        if (actualCount <= 0) return new IntPtr[0];

        if (actualCount != layouts.Length) {
            Array.Resize(ref layouts, actualCount);
        }

        return layouts;
    }

    public static IntPtr GetThreadFocusWindow(IntPtr hWnd) {
        uint processId;
        uint threadId = GetWindowThreadProcessId(hWnd, out processId);
        if (threadId == 0) return IntPtr.Zero;

        GUITHREADINFO threadInfo = new GUITHREADINFO();
        threadInfo.cbSize = Marshal.SizeOf(typeof(GUITHREADINFO));
        return GetGUIThreadInfo(threadId, ref threadInfo)
            ? threadInfo.hwndFocus
            : IntPtr.Zero;
    }

    public static IntPtr FindTargetWindow(uint excludedProcessId) {
        IntPtr foreground = GetForegroundWindow();
        if (foreground != IntPtr.Zero) {
            uint processId;
            GetWindowThreadProcessId(foreground, out processId);
            if (processId != excludedProcessId) return foreground;
        }

        IntPtr found = IntPtr.Zero;
        EnumWindows(delegate(IntPtr hWnd, IntPtr lParam) {
            uint processId;
            GetWindowThreadProcessId(hWnd, out processId);
            if (processId == excludedProcessId) return true;
            if (!IsWindowVisible(hWnd) || IsIconic(hWnd)) return true;
            if (GetWindowTextLength(hWnd) == 0) return true;

            long exStyle = GetWindowLongPtr(hWnd, GWL_EXSTYLE).ToInt64();
            if ((exStyle & (WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE)) != 0) {
                return true;
            }

            StringBuilder className = new StringBuilder(256);
            GetClassName(hWnd, className, className.Capacity);
            switch (className.ToString()) {
                case "Progman":
                case "WorkerW":
                case "Shell_TrayWnd":
                case "Shell_SecondaryTrayWnd":
                case "NotifyIconOverflowWindow":
                case "TaskListThumbnailWnd":
                case "DV2ControlHost":
                case "tooltips_class32":
                    return true;
            }

            found = hWnd;
            return false;
        }, IntPtr.Zero);

        return found;
    }
}
'@

function Write-Result {
    param([hashtable]$Result)

    [pscustomobject]$Result | ConvertTo-Json -Compress
}

function Invoke-KeyboardLayoutSwitch {
    $foreground = [CanopyKeyboardLayout]::GetForegroundWindow()
    $foregroundProcessId = [uint32]0
    if ($foreground -ne [IntPtr]::Zero) {
        [void][CanopyKeyboardLayout]::GetWindowThreadProcessId(
            $foreground,
            [ref]$foregroundProcessId
        )
    }

    $isZebar = $false
    if ($foregroundProcessId -ne 0) {
        $process = Get-Process -Id $foregroundProcessId -ErrorAction SilentlyContinue
        $isZebar = $process -and ($process.ProcessName -like 'zebar*')
    }

    $target = $foreground
    if ($foreground -eq [IntPtr]::Zero -or $isZebar) {
        $target = [CanopyKeyboardLayout]::FindTargetWindow($foregroundProcessId)
    }

    if ($target -eq [IntPtr]::Zero) {
        Write-Log 'result: no-target-window'
        return @{ switched = $false; reason = 'no-target-window' }
    }

    $targetProcessId = [uint32]0
    [void][CanopyKeyboardLayout]::GetWindowThreadProcessId(
        $target,
        [ref]$targetProcessId
    )
    $targetProcess = Get-Process -Id $targetProcessId -ErrorAction SilentlyContinue
    $focusTarget = [CanopyKeyboardLayout]::GetThreadFocusWindow($target)
    if ($focusTarget -eq [IntPtr]::Zero) {
        $focusTarget = $target
    }

    $installed = @([CanopyKeyboardLayout]::GetInstalledLayouts())
    if ($installed.Count -lt 2) {
        Write-Log 'result: single-layout'
        return @{ switched = $false; reason = 'single-layout' }
    }

    $current = [CanopyKeyboardLayout]::GetThreadLayout($target)
    $currentIndex = -1
    for ($i = 0; $i -lt $installed.Count; $i++) {
        if ($installed[$i].Equals($current)) {
            $currentIndex = $i
            break
        }
    }

    $nextIndex = if ($currentIndex -ge 0) {
        ($currentIndex + 1) % $installed.Count
    } else {
        0
    }
    $next = $installed[$nextIndex]
    $languageId = [int]($next.ToInt64() -band 0xFFFF)
    $layoutName = [System.Globalization.CultureInfo]::GetCultureInfo(
        $languageId
    ).Name

    $posted = [CanopyKeyboardLayout]::PostMessage(
        $focusTarget,
        [CanopyKeyboardLayout]::WM_INPUTLANGCHANGEREQUEST,
        [intptr]$next,
        [IntPtr]::Zero
    )
    Write-Log (
        "target hwnd=$target pid=$targetProcessId " +
        "name='$($targetProcess.ProcessName)'; focus hwnd=$focusTarget; " +
        "current=$current index=$currentIndex; next=$layoutName; posted=$posted"
    )

    return @{
        switched = [bool]$posted
        layout = $layoutName
    }
}

function Test-ZebarProcess {
    param([int]$ProcessId)

    $process = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue
    return $process -and ($process.ProcessName -like 'zebar*')
}

function Get-ZebarParentProcessId {
    $processInfo = Get-CimInstance Win32_Process -Filter "ProcessId=$PID"
    if (-not $processInfo) {
        throw 'Unable to identify the process that started the keyboard helper.'
    }

    $parentId = [int]$processInfo.ParentProcessId
    if (-not (Test-ZebarProcess $parentId)) {
        throw 'The keyboard helper must be started by Zebar.'
    }

    return $parentId
}

function Send-KeyboardHelperRequest {
    param(
        [int]$Port,
        [string]$Path,
        [string]$Token
    )

    $request = [System.Net.HttpWebRequest]::Create(
        "http://127.0.0.1:$Port$Path"
    )
    $request.Method = 'POST'
    $request.ContentType = 'text/plain'
    $request.Timeout = 500
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Token)
    $request.ContentLength = $bytes.Length

    $stream = $request.GetRequestStream()
    try {
        $stream.Write($bytes, 0, $bytes.Length)
    } finally {
        $stream.Dispose()
    }

    $response = $request.GetResponse()
    try {
        return [int]$response.StatusCode
    } finally {
        $response.Close()
    }
}

function Start-KeyboardLayoutHelper {
    $parentProcessId = Get-ZebarParentProcessId

    $portProbe = [System.Net.Sockets.TcpListener]::new(
        [System.Net.IPAddress]::Loopback,
        0
    )
    $portProbe.Start()
    $port = [int]$portProbe.LocalEndpoint.Port
    $portProbe.Stop()

    $token = [Guid]::NewGuid().ToString('N')
    $argumentLine = (
        '-NoProfile -NonInteractive -File "{0}" -Mode serve ' +
        '-Port {1} -Token {2} -ParentProcessId {3}'
    ) -f $PSCommandPath, $port, $token, $parentProcessId
    $worker = Start-Process `
        -FilePath (Join-Path $PSHOME 'powershell.exe') `
        -ArgumentList $argumentLine `
        -WindowStyle Hidden `
        -PassThru

    $deadline = (Get-Date).AddSeconds(10)
    while ((Get-Date) -lt $deadline) {
        if ($worker.HasExited) {
            throw 'The keyboard helper exited before it became ready.'
        }

        try {
            $status = Send-KeyboardHelperRequest `
                -Port $port `
                -Path '/ready' `
                -Token $token
            if ($status -eq 200) {
                return @{
                    url = "http://127.0.0.1:$port"
                    token = $token
                }
            }
        } catch [System.Net.WebException] {
            Start-Sleep -Milliseconds 50
        }
    }

    if (-not $worker.HasExited) {
        Stop-Process -Id $worker.Id
    }
    throw 'Timed out while starting the keyboard helper.'
}

function Write-KeyboardHelperResponse {
    param(
        [System.Net.HttpListenerContext]$Context,
        [int]$StatusCode,
        [hashtable]$Body
    )

    $response = $Context.Response
    $response.StatusCode = $StatusCode
    $response.Headers['Access-Control-Allow-Origin'] = '*'
    $response.Headers['Access-Control-Allow-Methods'] = 'POST, OPTIONS'
    $response.Headers['Access-Control-Allow-Headers'] = 'content-type'
    $response.Headers['Access-Control-Allow-Private-Network'] = 'true'

    if ($null -ne $Body) {
        $json = [pscustomobject]$Body | ConvertTo-Json -Compress
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
        $response.ContentType = 'application/json; charset=utf-8'
        $response.ContentLength64 = $bytes.Length
        $response.OutputStream.Write($bytes, 0, $bytes.Length)
    }

    $response.Close()
}

function Start-KeyboardLayoutServer {
    if ($Port -lt 1024 -or $Port -gt 65535) {
        throw 'The keyboard helper port is invalid.'
    }
    if ($Token -notmatch '^[0-9a-f]{32}$') {
        throw 'The keyboard helper token is invalid.'
    }
    if (-not (Test-ZebarProcess $ParentProcessId)) {
        throw 'The Canopy bar process is no longer running.'
    }

    $listener = [System.Net.HttpListener]::new()
    $listener.Prefixes.Add("http://127.0.0.1:$Port/")
    try {
        $listener.Start()
        Write-Log "helper started pid=$PID port=$Port parent=$ParentProcessId"

        while ($true) {
            $pending = $listener.GetContextAsync()
            while (-not $pending.Wait(1000)) {
                if (-not (Test-ZebarProcess $ParentProcessId)) {
                    Write-Log 'helper stopping: Zebar exited'
                    return
                }
            }

            $context = $pending.Result
            $stopAfterResponse = $false
            try {
                $request = $context.Request
                if ($request.HttpMethod -eq 'OPTIONS') {
                    Write-KeyboardHelperResponse $context 204 $null
                    continue
                }
                if ($request.HttpMethod -ne 'POST') {
                    Write-KeyboardHelperResponse $context 405 @{ error = 'method-not-allowed' }
                    continue
                }

                $reader = [System.IO.StreamReader]::new(
                    $request.InputStream,
                    $request.ContentEncoding
                )
                try {
                    $requestToken = $reader.ReadToEnd()
                } finally {
                    $reader.Dispose()
                }
                if (-not [string]::Equals(
                    $requestToken,
                    $Token,
                    [System.StringComparison]::Ordinal
                )) {
                    Write-KeyboardHelperResponse $context 403 @{ error = 'forbidden' }
                    continue
                }

                switch ($request.Url.AbsolutePath) {
                    '/ready' {
                        Write-KeyboardHelperResponse $context 200 @{ ready = $true }
                    }
                    '/switch' {
                        $result = Invoke-KeyboardLayoutSwitch
                        Write-KeyboardHelperResponse $context 200 $result
                    }
                    '/shutdown' {
                        Write-KeyboardHelperResponse $context 200 @{ stopping = $true }
                        $stopAfterResponse = $true
                    }
                    default {
                        Write-KeyboardHelperResponse $context 404 @{ error = 'not-found' }
                    }
                }
            } catch {
                Write-Log "helper request failed: $($_.Exception.Message)"
                try {
                    Write-KeyboardHelperResponse $context 500 @{ error = 'request-failed' }
                } catch {
                    Write-Log "helper response failed: $($_.Exception.Message)"
                }
            }

            if ($stopAfterResponse) {
                break
            }
        }
    } finally {
        if ($listener.IsListening) {
            $listener.Stop()
        }
        $listener.Close()
        Write-Log 'helper stopped'
    }
}

switch ($Mode) {
    'next' {
        Write-Result (Invoke-KeyboardLayoutSwitch)
    }
    'start' {
        Write-Result (Start-KeyboardLayoutHelper)
    }
    'serve' {
        Start-KeyboardLayoutServer
    }
}
