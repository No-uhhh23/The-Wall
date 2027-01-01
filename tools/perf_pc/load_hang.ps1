# Does the town's loading ever hang? Loads it again and again through the real loading screen. Goes on in the folder
# lag_run.ps1 left (%TEMP%\the-wall-lag, with its COPY of the user folder). Args: godot.exe, commit, number of loads
# A load that is not through in 180 s is dumped (out\*.dmp: a small one with every thread's stack, and a full one of the
# first hang; they stay on this PC) and ended; after 3 hangs it stops.
# Never writes in the real project or the real user folder. Stops only the Godot it started itself.
$ErrorActionPreference = 'Stop'
$godot = $args[0]; $commit = $args[1]; $loads = [int]$args[2]
$proj = 'C:\Users\noahm\OneDrive\Documents\the-wall'
$realUser = Join-Path $env:APPDATA 'Godot\app_userdata\The Wall'
$tmp = Join-Path $env:TEMP 'the-wall-lag'
$copy = Join-Path $tmp 'game'
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Idle {
  [StructLayout(LayoutKind.Sequential)] struct L { public uint s; public uint t; }
  [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref L l);
  public static double Secs() { L l = new L(); l.s = 8; GetLastInputInfo(ref l); return unchecked((uint)Environment.TickCount - l.t) / 1000.0; }
}
'@
Add-Type @'
using System; using System.IO; using System.Diagnostics; using System.Runtime.InteropServices;
public static class Dump {
  [DllImport("dbghelp.dll", SetLastError=true)] static extern bool MiniDumpWriteDump(IntPtr p, uint id, IntPtr f, uint kind, IntPtr a, IntPtr b, IntPtr c);
  public static bool Write(Process p, string path, uint kind) {
    using (var f = new FileStream(path, FileMode.Create)) return MiniDumpWriteDump(p.Handle, (uint)p.Id, f.SafeFileHandle.DangerousGetHandle(), kind, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
  }
}
'@
$mine = 0; $hung = 0
# The game started here may start helpers of its own (the town built ahead): they run in the test copy, so their
# command line names it. They are ours, and are ended with the run.
function Ours($id) { $c = (Get-CimInstance Win32_Process -Filter "ProcessId=$id" -ErrorAction SilentlyContinue); $c -and $c.Name -like '*godot*' -and $c.CommandLine -like '*the-wall-lag*' }
function Gone($id) { -not (Get-Process -Id $id -ErrorAction SilentlyContinue) }
function Games { Get-Process | Where-Object { ($_.ProcessName -like '*godot*' -or $_.ProcessName -like 'The Wall*' -or $_.ProcessName -like 'TheWall*') -and $_.Id -ne $script:mine } }
function Other { Games | Where-Object { -not (Ours $_.Id) -and -not (Gone $_.Id) } }
function Sweep { Games | Where-Object { Ours $_.Id } | ForEach-Object { Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue } }
function Guard($idle) {
  if (Other) { Write-Output 'STOP: a Godot or the game is open'; exit 3 }
  if ([Idle]::Secs() -lt $idle) { Write-Output "STOP: someone used the PC $([int][Idle]::Secs()) s ago"; exit 6 }
}
if (-not (Test-Path $godot)) { Write-Output "STOP: no Godot at $godot"; exit 4 }
if (-not (Test-Path (Join-Path $copy 'project.godot'))) { Write-Output "STOP: no $copy, run lag_run.ps1 first"; exit 5 }
Guard 600
$before = (Get-ChildItem $realUser -File | Where-Object { $_.Name -like 'save_*' -or $_.Name -like 'settings*' } | Get-FileHash).Hash -join ','
$tmpUser = Join-Path $tmp 'Godot\app_userdata\The Wall'
if (-not (Test-Path (Join-Path $tmpUser 'vulkan'))) { Write-Output 'STOP: no copied store'; exit 9 }
$ErrorActionPreference = 'Continue'
git -C $copy fetch -q https://github.com/No-uhhh23/The-Wall.git claude/project-thread-vu5eej
git -C $copy checkout -q --detach $commit
$ErrorActionPreference = 'Stop'
$head = git -C $copy rev-parse HEAD
Write-Output "copy at $head"
if (-not (Test-Path (Join-Path $copy 'tests\lag_walk.gd'))) { Write-Output 'STOP: the copy has no lag_walk.gd'; exit 7 }
$oldApp = $env:APPDATA; $env:APPDATA = $tmp
function Go($name, $secs, [string[]]$a) {
  Guard 120
  $o = Join-Path $tmp "out\$name.log"; $t = Get-Date
  $p = Start-Process $godot -ArgumentList $a -WorkingDirectory $copy -PassThru -RedirectStandardOutput $o -RedirectStandardError "$o.err"
  $script:mine = $p.Id; $why = 'time limit'
  while (-not $p.HasExited -and ((Get-Date) - $t).TotalSeconds -lt $secs) {
    Start-Sleep 2
    if ([Idle]::Secs() -lt 4) { $why = 'someone is using the PC'; break }
    if (Other) { $why = 'another Godot was opened'; break }
  }
  if (-not $p.HasExited -and $why -eq 'time limit') {
    $script:hung++
    $c0 = $p.TotalProcessorTime.TotalSeconds; Start-Sleep 3; $p.Refresh()
    Write-Output ("{0} HUNG: {1:n0} MB, {2} threads, {3:n1} s of processor time in 3 s" -f $name, ($p.WorkingSet64 / 1MB), $p.Threads.Count, ($p.TotalProcessorTime.TotalSeconds - $c0))
    try { Write-Output "   small dump: $([Dump]::Write($p, (Join-Path $tmp "out\$name.small.dmp"), 0x1041))"    # data segments, memory the stacks point to, thread info
      if ($script:hung -eq 1) { Write-Output "   full dump: $([Dump]::Write($p, (Join-Path $tmp "out\$name.full.dmp"), 0x1806))" } } catch { Write-Output "   no dump: $_" }
  }
  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force; $p.WaitForExit(20000) | Out-Null; Write-Output "$name STOPPED: $why" }
  $script:mine = 0
  Sweep
  Write-Output ("== {0}: {1:n0} s" -f $name, ((Get-Date) - $t).TotalSeconds)
  if ($why -ne 'time limit') { throw $why }
  Select-String -Path $o, "$o.err" -Pattern '^LAG|\[stall\]|Startup PSO|Invalid Vulkan|SCRIPT ERROR|self_list|main watch' | Select-Object -First 60 | ForEach-Object { $_.Line }
}
$q = '"' + $copy + '"'
$walk = @('--verbose', '--rendering-driver', 'vulkan', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--path', $q, '--script', 'res://tests/lag_walk.gd', '--', '--only=town', '--clean-quit')
$ov = Join-Path $copy 'override.cfg'
if (Test-Path $ov) { $env:APPDATA = $oldApp; Write-Output 'STOP: the copy has an override.cfg of its own'; exit 8 }
$walk += '--load-only'
try {
  Go 'H_import' 900 @('--headless', '--path', $q, '--import')
  Go 'H00_warmup' 900 $walk
  for ($i = 1; $i -le $loads -and $hung -lt 3; $i++) { Go ('H{0:d2}' -f $i) 180 $walk; Start-Sleep 3 }
  Write-Output "$hung of $($i - 1) loads hung"
} catch { Write-Output "ENDED EARLY: $_" } finally { $env:APPDATA = $oldApp }
$after = (Get-ChildItem $realUser -File | Where-Object { $_.Name -like 'save_*' -or $_.Name -like 'settings*' } | Get-FileHash).Hash -join ','
Write-Output ('saves and settings unchanged: ' + ($before -eq $after))
Write-Output "logs in $tmp\out"
