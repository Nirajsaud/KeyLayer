param([string]$Exe, [string]$Dir)
# Checks the settings file and the window's place:
#  a damaged settings file is kept and the backup used instead; without a backup the user is told
#  a settings file another program has open is never replaced
#  the window fits its screen, and comes back where it was
if (Get-Process KeyLayer -ErrorAction SilentlyContinue) { "KeyLayer is already running - not testing over it."; exit 1 }

Add-Type -AssemblyName System.Windows.Forms, UIAutomationClient, UIAutomationTypes
Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class ST {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, EnumProc p, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int t, uint f);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, int m, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    // The message box (dialog = true) or the main window of a process, or zero.
    public static IntPtr Find(int pid, bool dialog) {
        IntPtr found = IntPtr.Zero;
        EnumWindows((h, l) => {
            uint p; GetWindowThreadProcessId(h, out p);
            if (p != pid || !IsWindowVisible(h)) return true;
            var t = new StringBuilder(200); GetWindowText(h, t, 200);
            var c = new StringBuilder(200); GetClassName(h, c, 200);
            if (t.ToString() == "KeyLayer" && (c.ToString() == "#32770") == dialog) { found = h; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }
    public static string DialogText(IntPtr dialog) {
        var all = new StringBuilder();
        EnumChildWindows(dialog, (h, l) => { var s = new StringBuilder(2000); GetWindowText(h, s, 2000); all.Append(s).Append('|'); return true; }, IntPtr.Zero);
        return all.ToString();
    }
}
"@
[ST]::SetProcessDPIAware() | Out-Null
function Result($ok) { if ($ok) { 'PASS' } else { 'FAIL' } }
function Wait-Window($app, [bool]$dialog) {
    for ($i = 0; $i -lt 60; $i++) { $h = [ST]::Find($app.Id, $dialog); if ($h -ne 0) { return $h }; Start-Sleep -Milliseconds 250 }
    [IntPtr]::Zero
}
function Start-App {
    $env:KEYLAYER_CONFIG = $config
    $p = Start-Process $Exe -PassThru
    Remove-Item Env:KEYLAYER_CONFIG
    $p
}
function Stop-App($app) { Stop-Process -Id $app.Id -ErrorAction SilentlyContinue; $app.WaitForExit(5000) | Out-Null; Start-Sleep -Milliseconds 300 }
function Place($h) { $r = New-Object ST+RECT; [ST]::GetWindowRect($h, [ref]$r) | Out-Null; $r }

$work = Join-Path $Dir 'settings'
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory $work | Out-Null
$config = Join-Path $work 'config.json'
$good = @"
{
  "Version": 1, "TrayTipShown": true, "FnWelcomeDismissed": true,
  "Mappings": [
    { "Name": "keep me", "Enabled": true, "BlockOriginal": true,
      "Trigger": { "Kind": "Key", "Vk": 135, "Modifiers": 0, "Description": "F24" },
      "Action": { "Type": "SendShortcut", "ShortcutVk": 124, "ShortcutMods": 0 } }
  ]
}
"@
[IO.File]::WriteAllText($config, $good)

# ---- the window fits its screen, and comes back where it was
$app = Start-App
$h = Wait-Window $app $false; Start-Sleep -Seconds 1
$r = Place $h
$area = [System.Windows.Forms.Screen]::FromHandle($h).WorkingArea
$fits = $r.L -ge $area.Left -and $r.T -ge $area.Top -and $r.R -le $area.Right -and $r.B -le $area.Bottom
"Window: first time      : {0},{1} to {2},{3} on {4}  => {5}" -f $r.L, $r.T, $r.R, $r.B, $area, (Result $fits)
$primary = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
[ST]::SetWindowPos($h, [IntPtr]::Zero, $primary.Left + 40, $primary.Top + 30, 1000, 600, 0x14) | Out-Null
Start-Sleep -Milliseconds 300
$want = Place $h
[ST]::PostMessage($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null   # close it: KeyLayer stays in the tray
Start-Sleep -Seconds 2
Stop-App $app
$app = Start-App
$h = Wait-Window $app $false; Start-Sleep -Seconds 1
$r = Place $h
$same = [Math]::Abs($r.L - $want.L) -le 1 -and [Math]::Abs($r.T - $want.T) -le 1 -and [Math]::Abs($r.R - $want.R) -le 2 -and [Math]::Abs($r.B - $want.B) -le 2
"Window: opened again    : {0},{1} to {2},{3}, was {4},{5} to {6},{7}  => {8}" -f $r.L, $r.T, $r.R, $r.B, $want.L, $want.T, $want.R, $want.B, (Result $same)
Stop-App $app

# ---- a place on a screen that's gone, and one larger than the screen
foreach ($place in '{ "Left": -30000, "Top": -30000, "Width": 1000, "Height": 600, "Maximized": false }',
                   '{ "Left": 0, "Top": -200, "Width": 9000, "Height": 9000, "Maximized": false }') {
    [IO.File]::WriteAllText($config, $good.Replace('"Mappings"', "`"Window`": $place, `"Mappings`""))
    $app = Start-App
    $h = Wait-Window $app $false; Start-Sleep -Seconds 1
    $r = Place $h
    $area = [System.Windows.Forms.Screen]::FromHandle($h).WorkingArea
    $edge = 16   # the invisible border
    $fits = $r.L -ge $area.Left - $edge -and $r.T -ge $area.Top -and $r.R -le $area.Right + $edge -and $r.B -le $area.Bottom + $edge
    "Window: impossible place: {0},{1} to {2},{3} on {4}  => {5}" -f $r.L, $r.T, $r.R, $r.B, $area, (Result $fits)
    Stop-App $app
}

# ---- damaged file, with a backup from the saves above
[IO.File]::WriteAllText($config, $good.Substring(0, 200))
$app = Start-App
$d = Wait-Window $app $true
$text = [ST]::DialogText($d)
$loaded = [IO.File]::ReadAllText($config)
$kept = @(Get-ChildItem $work -Filter '*.unreadable').Count
"Damaged, with a backup  : told={0}, shortcut back={1}, damaged file kept={2}  => {3}" -f ($text -match 'backup from'), ($loaded -match 'keep me'), $kept, (Result ($text -match 'backup from' -and $loaded -match 'keep me' -and $kept -eq 1))
Stop-App $app

# ---- damaged file, no backup
Remove-Item (Join-Path $work 'config-backups') -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $work '*.unreadable')
[IO.File]::WriteAllText($config, 'not json')
$app = Start-App
$d = Wait-Window $app $true
$text = [ST]::DialogText($d)
$kept = @(Get-ChildItem $work -Filter '*.unreadable' | Where-Object { [IO.File]::ReadAllText($_.FullName) -eq 'not json' }).Count
"Damaged, no backup      : told={0}, damaged file kept={1}  => {2}" -f ($text -match 'no backup'), $kept, (Result ($text -match 'no backup' -and $kept -eq 1))
Stop-App $app

# ---- another program has the file open: asked to try again, and the file stays as it is
[IO.File]::WriteAllText($config, $good)
$lock = [IO.File]::Open($config, 'Open', 'Read', 'None')
$app = Start-App
$d = Wait-Window $app $true
$text = [ST]::DialogText($d)
$lock.Close()
[ST]::PostMessage($d, 0x0111, [IntPtr]1, [IntPtr]::Zero) | Out-Null   # OK: try again
$h = Wait-Window $app $false
$after = [IO.File]::ReadAllText($config)
"File open elsewhere     : told={0}, opens after trying again={1}, file untouched={2}  => {3}" -f ($text -match "can't open its settings"), ($h -ne 0), ($after -eq $good), (Result ($text -match "can't open its settings" -and $h -ne 0 -and $after -eq $good))
Stop-App $app
