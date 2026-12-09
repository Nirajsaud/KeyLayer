param([string]$Exe, [string]$Dir, [string]$Drive)
# Mouse buttons, with simulated clicks over a test window: shortcuts on the side and middle buttons (alone, with Ctrl,
# with the KeyLayer Fn key), swallowing or keeping the click, repeat while held, act as another key, tilting the
# wheel, a shortcut for one mouse leaving clicks from elsewhere alone, recording a button in the shortcut editor, the
# Test keys page, and no mouse hook at all when no shortcut uses a mouse button.
# (Simulated clicks come from no mouse, so a one-mouse shortcut running for its own mouse needs a real click.)
if (Get-Process KeyLayer -ErrorAction SilentlyContinue) { "KeyLayer is already running - not testing over it."; exit 1 }

$config = @"
{
  "Version": 1, "TrayTipShown": true, "CustomFnVk": 145,
  "Mappings": [
    { "Name": "Back", "Enabled": true, "BlockOriginal": true,
      "Trigger": { "Kind": "Key", "Vk": 5, "Modifiers": 0, "Description": "Mouse Back" },
      "Action": { "Type": "SendShortcut", "ShortcutVk": 124, "ShortcutMods": 0 } },
    { "Name": "Ctrl+Forward", "Enabled": true, "BlockOriginal": true,
      "Trigger": { "Kind": "Key", "Vk": 6, "Modifiers": 1, "Description": "Ctrl + Mouse Forward" },
      "Action": { "Type": "SendShortcut", "ShortcutVk": 125, "ShortcutMods": 0 } },
    { "Name": "Middle keeps its click", "Enabled": true, "BlockOriginal": false,
      "Trigger": { "Kind": "Key", "Vk": 4, "Modifiers": 0, "Description": "Mouse Middle" },
      "Action": { "Type": "SendShortcut", "ShortcutVk": 126, "ShortcutMods": 0 } },
    { "Name": "Shift+Back repeats", "Enabled": true, "BlockOriginal": true, "RepeatWhileHeld": true,
      "Trigger": { "Kind": "Key", "Vk": 5, "Modifiers": 2, "Description": "Shift + Mouse Back" },
      "Action": { "Type": "SendShortcut", "ShortcutVk": 127, "ShortcutMods": 0 } },
    { "Name": "Fn+Back acts as Shift", "Enabled": true, "BlockOriginal": true,
      "Trigger": { "Kind": "Key", "Vk": 5, "Modifiers": 16, "Description": "Fn + Mouse Back" },
      "Action": { "Type": "HoldKey", "ShortcutVk": 160, "ShortcutMods": 0 } },
    { "Name": "Tilt right", "Enabled": true, "BlockOriginal": true,
      "Trigger": { "Kind": "Key", "Vk": 15, "Modifiers": 0, "Description": "Wheel Right" },
      "Action": { "Type": "SendShortcut", "ShortcutVk": 128, "ShortcutMods": 0 } },
    { "Name": "Middle on one mouse", "Enabled": true, "BlockOriginal": true,
      "Trigger": { "Kind": "Key", "Vk": 4, "Modifiers": 0, "Description": "Mouse Middle", "Keyboard": "FFFF:FFFE", "KeyboardName": "Test mouse" },
      "Action": { "Type": "SendShortcut", "ShortcutVk": 129, "ShortcutMods": 0 } }
  ]
}
"@
$noMouseConfig = @"
{
  "Version": 1, "TrayTipShown": true,
  "Mappings": [
    { "Name": "F24", "Enabled": true, "BlockOriginal": true,
      "Trigger": { "Kind": "Key", "Vk": 135, "Modifiers": 0, "Description": "F24" },
      "Action": { "Type": "SendShortcut", "ShortcutVk": 124, "ShortcutMods": 0 } }
  ]
}
"@
$anyMouseConfig = @"
{
  "Version": 1, "TrayTipShown": true,
  "Mappings": [
    { "Name": "Back", "Enabled": true, "BlockOriginal": true,
      "Trigger": { "Kind": "Key", "Vk": 5, "Modifiers": 0, "Description": "Mouse Back" },
      "Action": { "Type": "SendShortcut", "ShortcutVk": 124, "ShortcutMods": 0 } }
  ]
}
"@
$configPath = Join-Path $Dir 'test-mouse-config.json'
$noMousePath = Join-Path $Dir 'test-no-mouse-config.json'
$anyMousePath = Join-Path $Dir 'test-any-mouse-config.json'
Set-Content $configPath $config -Encoding utf8
Set-Content $noMousePath $noMouseConfig -Encoding utf8
Set-Content $anyMousePath $anyMouseConfig -Encoding utf8

Add-Type -AssemblyName System.Windows.Forms, UIAutomationClient, UIAutomationTypes
Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Threading;
public static class MT {
    delegate IntPtr Proc(int n, IntPtr w, IntPtr l);
    static Proc kproc, mproc; static IntPtr khook, mhook;
    // What reached this test: keys as "7Cv" / "7C^" (* = sent by KeyLayer), buttons as "X1v", "X2^", "Mv" ..., tilts as "T"
    public static List<string> Seen = new List<string>();
    [DllImport("user32.dll")] static extern IntPtr SetWindowsHookEx(int id, Proc p, IntPtr mod, uint tid);
    [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr h, int n, IntPtr w, IntPtr l);
    [DllImport("kernel32.dll")] static extern IntPtr GetModuleHandle(string n);
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr hwnd; public uint msg; public IntPtr w, l; public uint time; public int x, y; }
    [DllImport("user32.dll")] static extern bool PeekMessage(out MSG m, IntPtr h, uint a, uint b, uint remove);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref MSG m);
    [DllImport("user32.dll")] static extern IntPtr DispatchMessage(ref MSG m);
    [StructLayout(LayoutKind.Sequential)] struct KI { public ushort vk, scan; public uint flags, time; public IntPtr extra; }
    [StructLayout(LayoutKind.Explicit, Size = 40)] struct KINPUT { [FieldOffset(0)] public uint type; [FieldOffset(8)] public KI ki; }
    [StructLayout(LayoutKind.Sequential)] struct MI { public int dx, dy; public uint data, flags, time; public IntPtr extra; }
    [StructLayout(LayoutKind.Explicit, Size = 40)] struct MINPUT { [FieldOffset(0)] public uint type; [FieldOffset(8)] public MI mi; }
    [DllImport("user32.dll", EntryPoint = "SendInput")] static extern uint SendKeys(uint n, KINPUT[] i, int size);
    [DllImport("user32.dll", EntryPoint = "SendInput")] static extern uint SendMouse(uint n, MINPUT[] i, int size);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int l, t, r, b; }
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vk);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);

    public static void Install() {
        kproc = KeyCallback; mproc = MouseCallback;
        khook = SetWindowsHookEx(13, kproc, GetModuleHandle(null), 0);
        mhook = SetWindowsHookEx(14, mproc, GetModuleHandle(null), 0);
    }
    public static void Remove() { UnhookWindowsHookEx(khook); UnhookWindowsHookEx(mhook); }
    static IntPtr KeyCallback(int n, IntPtr w, IntPtr l) {
        if (n >= 0) {
            int vk = Marshal.ReadInt32(l); long extra = Marshal.ReadInt64(l, 16); int msg = w.ToInt32();
            if (vk != 0xE8) Seen.Add(string.Format("{0:X2}{1}{2}", vk, (msg == 0x100 || msg == 0x104) ? "v" : "^", extra == 0x4B4C5952 ? "*" : ""));
        }
        return CallNextHookEx(khook, n, w, l);
    }
    static IntPtr MouseCallback(int n, IntPtr w, IntPtr l) {
        if (n >= 0) {
            int msg = w.ToInt32(); int button = Marshal.ReadInt32(l, 8) >> 16;
            if (msg == 0x207) Seen.Add("Mv"); else if (msg == 0x208) Seen.Add("M^");
            else if (msg == 0x20B) Seen.Add("X" + button + "v"); else if (msg == 0x20C) Seen.Add("X" + button + "^");
            else if (msg == 0x20E) Seen.Add("T");
        }
        return CallNextHookEx(mhook, n, w, l);
    }
    public static void Pump(int ms) {
        int end = Environment.TickCount + ms; MSG m;
        while (Environment.TickCount < end) { while (PeekMessage(out m, IntPtr.Zero, 0, 0, 1)) { TranslateMessage(ref m); DispatchMessage(ref m); } Thread.Sleep(5); }
    }
    public static void Key(ushort vk, bool up) {
        KINPUT[] i = new KINPUT[1]; i[0].type = 1; i[0].ki.vk = vk; if (up) i[0].ki.flags = 2;
        SendKeys(1, i, Marshal.SizeOf(typeof(KINPUT))); Pump(60);
    }
    // flags: 0x20 middle down, 0x40 middle up, 0x80 side down, 0x100 side up, 0x1000 wheel tilt;
    // data: 1 = back, 2 = forward, or for a tilt how far (120 = one notch to the right)
    public static void Mouse(uint flags, uint data) {
        MINPUT[] i = new MINPUT[1]; i[0].type = 0; i[0].mi.flags = flags; i[0].mi.data = data;
        SendMouse(1, i, Marshal.SizeOf(typeof(MINPUT))); Pump(60);
    }
    public static void Click(uint down, uint up, uint data) { Mouse(down, data); Mouse(up, data); }
    public static void CursorTo(IntPtr h) { RECT r; GetWindowRect(h, out r); SetCursorPos((r.l + r.r) / 2, (r.t + r.b) / 2); }
    public static void Front(IntPtr h) { Key(0xE8, false); Key(0xE8, true); SetForegroundWindow(h); Pump(400); CursorTo(h); }
    public static bool Down(int vk) { return (GetAsyncKeyState(vk) & 0x8000) != 0; }
}
"@
$XDOWN = 0x80; $XUP = 0x100; $MDOWN = 0x20; $MUP = 0x40; $TILT = 0x1000; $BACK = 1; $FORWARD = 2; $RIGHT = 120
function Count($p) { @([MT]::Seen | Where-Object { $_ -eq $p }).Count }
function Sent { @([MT]::Seen | Where-Object { $_ -match '\*$' }).Count }
function Result($ok) { if ($ok) { 'PASS' } else { 'FAIL' } }

# Every text in a window (UI Automation raw view, so text inside lists and buttons is found too).
$UIA = [System.Windows.Automation.AutomationElement]
function Texts([IntPtr]$hwnd) {
    $walker = [System.Windows.Automation.TreeWalker]::RawViewWalker
    $stack = New-Object System.Collections.Stack; $stack.Push($UIA::FromHandle($hwnd)); $out = @()
    while ($stack.Count -gt 0) {
        $e = $stack.Pop(); $out += $e.Current.Name
        $c = $walker.GetFirstChild($e); while ($c) { $stack.Push($c); $c = $walker.GetNextSibling($c) }
    }
    $out
}
function Press([IntPtr]$hwnd, $name) {
    $cond = New-Object System.Windows.Automation.PropertyCondition($UIA::NameProperty, $name)
    $el = $UIA::FromHandle($hwnd).FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)
    if ($el) { $el.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke() } else { "  '$name' not found" }
}
# What a dropdown (like the Mouse box) shows.
function Value([IntPtr]$hwnd, $name) {
    $cond = New-Object System.Windows.Automation.AndCondition(
        (New-Object System.Windows.Automation.PropertyCondition($UIA::NameProperty, $name)),
        (New-Object System.Windows.Automation.PropertyCondition($UIA::ControlTypeProperty, [System.Windows.Automation.ControlType]::ComboBox)))
    $el = $UIA::FromHandle($hwnd).FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)
    if ($el) { $el.GetCurrentPattern([System.Windows.Automation.SelectionPattern]::Pattern).Current.GetSelection() | ForEach-Object { $_.Current.Name } }
}
function Diagnostics($app) {
    & $Drive -ProcessId $app.Id -Window "KeyLayer" -Action select -Name "Settings" | Out-Null
    [MT]::Pump(800)
    & $Drive -ProcessId $app.Id -Window "KeyLayer" -Action invoke -Name "Copy diagnostics" | Out-Null
    [MT]::Pump(1500)
    (Get-Clipboard -Raw) -split "`r?`n" | Where-Object { $_ -like 'Mouse hook:*' }
}

$userClip = Get-Clipboard -Raw
$cursor = [System.Windows.Forms.Cursor]::Position
[MT]::Install()
$env:KEYLAYER_CONFIG = $configPath
$app = Start-Process $Exe -PassThru
Remove-Item Env:KEYLAYER_CONFIG
[MT]::Pump(3000); $app.Refresh()

$form = New-Object System.Windows.Forms.Form -Property @{ Text = 'KeyLayer mouse test'; Width = 480; Height = 200 }
$box = New-Object System.Windows.Forms.TextBox -Property @{ Dock = 'Fill'; Multiline = $true }
$form.Controls.Add($box); $form.Show(); [MT]::Pump(300)
[MT]::Front($form.Handle); $box.Focus() | Out-Null

# ---- side button with a shortcut: runs it, and neither the press nor the release reaches the app
[MT]::Seen.Clear(); [MT]::Click($XDOWN, $XUP, $BACK); [MT]::Pump(500)
$ran = Count '7Cv*'; $reached = (Count 'X1v') + (Count 'X1^')
"Back button            : ran its shortcut {0}x (want 1), reached the app {1}x (want 0)  => {2}" -f $ran, $reached, (Result ($ran -eq 1 -and $reached -eq 0))

# ---- side button without a shortcut: untouched
[MT]::Seen.Clear(); [MT]::Click($XDOWN, $XUP, $FORWARD); [MT]::Pump(400)
$ok = (Count 'X2v') -eq 1 -and (Count 'X2^') -eq 1 -and (Sent) -eq 0
"Forward, no shortcut   : press and release reached the app, nothing ran  => {0}" -f (Result $ok)

# ---- Ctrl + side button
[MT]::Seen.Clear(); [MT]::Key(0xA2, $false); [MT]::Click($XDOWN, $XUP, $FORWARD); [MT]::Key(0xA2, $true); [MT]::Pump(500)
$ran = Count '7Dv*'; $reached = (Count 'X2v') + (Count 'X2^')
"Ctrl + Forward         : ran its shortcut {0}x (want 1), reached the app {1}x (want 0)  => {2}" -f $ran, $reached, (Result ($ran -eq 1 -and $reached -eq 0))

# ---- middle button that keeps its normal job
# (Mouse software that swallows the click and sends it again, as some mouse apps do, mustn't make it run twice.)
[MT]::Seen.Clear(); [MT]::Click($MDOWN, $MUP, 0); [MT]::Pump(1000)
$ran = Count '7Ev*'; $ok = (Count 'Mv') -ge 1 -and (Count 'M^') -ge 1
"Middle, keeps its click: ran its shortcut {0}x (want 1), click reached the app={1}  => {2}" -f $ran, $ok, (Result ($ran -eq 1 -and $ok))
if (-not ($ran -eq 1 -and $ok)) { "  seen: " + ([MT]::Seen -join ' ') }
# The same button also has a shortcut for one mouse. A simulated click comes from no mouse, so that one stays out.
$oneMouse = Count '81v*'
"One-mouse shortcut     : ran {0}x for a click from no mouse (want 0)  => {1}" -f $oneMouse, (Result ($oneMouse -eq 0))

# ---- tilting the wheel: held (the mouse keeps sending it) runs the shortcut once, and a new tilt runs it again
[MT]::Seen.Clear()
1..6 | ForEach-Object { [MT]::Mouse($TILT, $RIGHT) }
[MT]::Pump(700)
$held = Count '80v*'
[MT]::Mouse($TILT, $RIGHT); [MT]::Pump(700)
$again = Count '80v*'; $reached = Count 'T'
"Tilt wheel right       : ran {0}x while held (want 1), {1}x after a new tilt (want 2), reached the app {2}x (want 0)  => {3}" -f $held, $again, $reached, (Result ($held -eq 1 -and $again -eq 2 -and $reached -eq 0))

# ---- repeat while held (mouse buttons don't auto-repeat: KeyLayer repeats on a timer), and it stops on release
[MT]::Seen.Clear(); [MT]::Key(0xA0, $false); [MT]::Mouse($XDOWN, $BACK); [MT]::Pump(1500)
$during = Count '7Fv*'
[MT]::Mouse($XUP, $BACK); [MT]::Key(0xA0, $true); [MT]::Pump(600)
$after = Count '7Fv*'; [MT]::Pump(800); $later = Count '7Fv*'; $reached = (Count 'X1v') + (Count 'X1^')
"Repeat while held      : ran {0}x while held 1.5 s (want 3 or more), kept going after release={1}, reached the app {2}x  => {3}" -f $during, ($later -ne $after), $reached, (Result ($during -ge 3 -and $later -eq $after -and $reached -eq 0))

# ---- KeyLayer Fn key (Scroll Lock) + side button acting as Shift
$box.Clear(); [MT]::Seen.Clear()
[MT]::Key(0x91, $false); [MT]::Mouse($XDOWN, $BACK); [MT]::Pump(200)
$shiftHeld = [MT]::Down(0x10)
[MT]::Key(0x41, $false); [MT]::Key(0x41, $true)
[MT]::Mouse($XUP, $BACK); [MT]::Key(0x91, $true); [MT]::Pump(300)
$shiftAfter = [MT]::Down(0x10)
"Fn + Back acts as Shift: Shift held={0}, typed '{1}' (want A), Shift let go={2}  => {3}" -f $shiftHeld, $box.Text, (-not $shiftAfter), (Result ($shiftHeld -and $box.Text -eq 'A' -and -not $shiftAfter))

# ---- the shortcut editor: clicks in it run no shortcuts, and a button can be recorded (KeyLayer's own window is in front)
[MT]::Front($app.MainWindowHandle)
& $Drive -ProcessId $app.Id -Window "KeyLayer" -Action invoke -Name "Add shortcut" | Out-Null
[MT]::Pump(1500)
$editor = [MT]::FindWindow([NullString]::Value, "Add shortcut")
[MT]::Front($editor)
[MT]::Seen.Clear(); [MT]::Click($XDOWN, $XUP, $BACK); [MT]::Pump(600)
$ranInEditor = Count '7Cv*'
Press $editor "Capture a key"; [MT]::Pump(600)
[MT]::Seen.Clear(); [MT]::Click($XDOWN, $XUP, $FORWARD); [MT]::Pump(1500)
$reached = (Count 'X2v') + (Count 'X2^')
$texts = Texts $editor
$recorded = $texts -contains 'Mouse Forward'; $anyMouse = (Value $editor 'Mouse') -eq 'Any mouse'
"Shortcut editor        : shortcut ran in it {0}x (want 0), recorded Mouse Forward={1}, Any mouse={2}, click reached it {3}x (want 0)  => {4}" -f $ranInEditor, $recorded, $anyMouse, $reached, (Result ($ranInEditor -eq 0 -and $recorded -and $anyMouse -and $reached -eq 0))
Press $editor "Cancel"; [MT]::Pump(800)

# ---- Test keys page shows mouse buttons
& $Drive -ProcessId $app.Id -Window "KeyLayer" -Action select -Name "Test keys" | Out-Null
[MT]::Pump(800); [MT]::Front($app.MainWindowHandle)
[MT]::Click($XDOWN, $XUP, $FORWARD); [MT]::Pump(1000)
$texts = Texts $app.MainWindowHandle
$row = [bool]($texts -match 'Mouse button 5 \(side, forward\)'); $kind = $texts -contains 'from Windows or another app'
"Test keys              : row for the forward button={0}, simulated click shown as from another app={1}  => {2}" -f $row, $kind, (Result ($row -and $kind))
if (-not ($row -and $kind)) { "  texts: " + (($texts | Where-Object { $_ -match 'Mouse|Key|button' }) -join ' | ') }

# ---- the mouse hook is there with a mouse shortcut, and not at all without one. Raw mouse input (which wakes
# KeyLayer on every move) is only on while a shortcut is for one mouse.
function Restart($path) {
    Stop-Process -Id $app.Id -ErrorAction SilentlyContinue; [MT]::Pump(1500)
    $env:KEYLAYER_CONFIG = $path
    $started = Start-Process $Exe -PassThru
    Remove-Item Env:KEYLAYER_CONFIG
    [MT]::Pump(3000); $started.Refresh(); $started
}
$oneMouse = Diagnostics $app
$app = Restart $anyMousePath; $anyMouse = Diagnostics $app
$app = Restart $noMousePath; $without = Diagnostics $app
$ok = $oneMouse -eq 'Mouse hook: installed, naming the mouse of each button' -and
      $anyMouse -eq 'Mouse hook: installed, not naming mice (no one-mouse shortcuts)' -and
      $without -like 'Mouse hook: not needed*not naming mice*'
"Mouse hook only if used: one-mouse '{0}', any mouse '{1}', none '{2}'  => {3}" -f $oneMouse, $anyMouse, $without, (Result $ok)

$form.Close()
Stop-Process -Id $app.Id -ErrorAction SilentlyContinue
[MT]::Remove()
[System.Windows.Forms.Cursor]::Position = $cursor
if ($userClip) { Set-Clipboard -Value $userClip } else { Set-Clipboard -Value $null }
"keys still down after test: Shift={0} Ctrl={1}" -f [MT]::Down(0x10), [MT]::Down(0x11)
