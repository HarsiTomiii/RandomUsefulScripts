# Opens the daily cookie button post in Firefox and left-clicks the middle of
# the Firefox window a fixed number of times. Press ESC at any time to stop early.
#
# Run:  powershell -ExecutionPolicy Bypass -File .\CookieClicker.ps1

# ---------------- Settings ----------------
$Url            = 'https://www.reddit.com/r/CookieMarket/comments/1y8fcuz/november_29th_daily_cookie_button/'
$TotalClicks    = 1000     # how many clicks in total
$ClickDelayMs   = 5     # pause between clicks (ms)
$PageLoadWaitMs = 4000    # time to wait for the page to load before clicking (ms)
$OffsetX        = 0       # shift the click point right (+) / left (-) from the center, in pixels
$OffsetY        = 0       # shift the click point down (+) / up (-) from the center, in pixels
# ------------------------------------------

Add-Type -Namespace Win32 -Name CookieClicker -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
[DllImport("user32.dll")] public static extern bool   SetProcessDpiAwarenessContext(System.IntPtr value);
[DllImport("user32.dll")] public static extern bool   SetProcessDPIAware();
[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern bool   SetForegroundWindow(System.IntPtr hWnd);
[DllImport("user32.dll")] public static extern uint   GetWindowThreadProcessId(System.IntPtr hWnd, out uint processId);
[DllImport("user32.dll")] public static extern bool   GetWindowRect(System.IntPtr hWnd, out RECT rect);
[DllImport("user32.dll")] public static extern bool   SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void   mouse_event(uint flags, uint dx, uint dy, uint data, System.UIntPtr extra);
[DllImport("user32.dll")] public static extern short  GetAsyncKeyState(int vKey);
'@
$Native = [Win32.CookieClicker]

$MOUSEEVENTF_LEFTDOWN = 0x0002
$MOUSEEVENTF_LEFTUP   = 0x0004
$VK_ESCAPE            = 0x1B

# Use real pixel coordinates on every monitor, also with different display scaling per monitor
if (-not $Native::SetProcessDpiAwarenessContext([IntPtr]-4)) {   # PER_MONITOR_AWARE_V2
    $Native::SetProcessDPIAware() | Out-Null
}

# Returns the Firefox window: the active window if it is Firefox, otherwise Firefox's main window
function Get-FirefoxWindow {
    $hwnd   = $Native::GetForegroundWindow()
    [uint32]$procId = 0
    $Native::GetWindowThreadProcessId($hwnd, [ref]$procId) | Out-Null
    $proc = Get-Process -Id $procId -ErrorAction SilentlyContinue
    if ($proc -and $proc.ProcessName -eq 'firefox') { return $hwnd }

    $proc = Get-Process firefox -ErrorAction SilentlyContinue |
            Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } |
            Select-Object -First 1
    if ($proc) { return $proc.MainWindowHandle }
    return [IntPtr]::Zero
}

Write-Host "Opening $Url in Firefox"
Start-Process firefox $Url

Write-Host "Waiting $($PageLoadWaitMs / 1000)s for the page to load..."
Start-Sleep -Milliseconds $PageLoadWaitMs

$hwnd = Get-FirefoxWindow
if ($hwnd -eq [IntPtr]::Zero) {
    Write-Host "Could not find the Firefox window. Nothing was clicked."
    exit 1
}
$Native::SetForegroundWindow($hwnd) | Out-Null

$rect = New-Object Win32.CookieClicker+RECT
$Native::GetWindowRect($hwnd, [ref]$rect) | Out-Null
$x = [int](($rect.Left + $rect.Right) / 2) + $OffsetX
$y = [int](($rect.Top + $rect.Bottom) / 2) + $OffsetY

Write-Host "Clicking at ($x, $y) $TotalClicks times, every $ClickDelayMs ms. Press ESC to stop."
$Native::GetAsyncKeyState($VK_ESCAPE) | Out-Null   # clear any earlier ESC press

for ($i = 1; $i -le $TotalClicks; $i++) {
    if ($Native::GetAsyncKeyState($VK_ESCAPE) -band 0x8000) {
        Write-Host "`nStopped by ESC after $($i - 1) clicks."
        exit
    }

    $Native::SetCursorPos($x, $y) | Out-Null
    $Native::mouse_event($MOUSEEVENTF_LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
    $Native::mouse_event($MOUSEEVENTF_LEFTUP,   0, 0, 0, [UIntPtr]::Zero)
    Write-Host -NoNewline "`rClick $i / $TotalClicks"

    if ($i -lt $TotalClicks) { Start-Sleep -Milliseconds $ClickDelayMs }
}

Write-Host "`nDone."
