# What each part of the picture costs (tests/part_cost.gd) on a separate COPY of the game with a COPY of the user folder. Args: godot.exe, commit, and 'more' for the
# second look only (finer questions, two runs)
# Never writes in the real project or the real user folder. Stops only the Godot it started itself.
$ErrorActionPreference = 'Stop'
$godot = $args[0]; $commit = $args[1]
$proj = 'C:\Users\noahm\OneDrive\Documents\the-wall'
$realUser = Join-Path $env:APPDATA 'Godot\app_userdata\The Wall'
$tmp = Join-Path $env:TEMP 'the-wall-parts'
$copy = Join-Path $tmp 'game'
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Idle {
  [StructLayout(LayoutKind.Sequential)] struct L { public uint s; public uint t; }
  [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref L l);
  public static double Secs() { L l = new L(); l.s = 8; GetLastInputInfo(ref l); return unchecked((uint)Environment.TickCount - l.t) / 1000.0; }
}
'@
$mine = 0
# The game started here may start helpers of its own (the town built ahead): they run in the test copy, so their
# command line names it. They are ours, and are ended with the run.
function Ours($id) { $c = (Get-CimInstance Win32_Process -Filter "ProcessId=$id" -ErrorAction SilentlyContinue); $c -and $c.Name -like '*godot*' -and $c.CommandLine -like '*the-wall-parts*' }
function Gone($id) { -not (Get-Process -Id $id -ErrorAction SilentlyContinue) }
function Games { Get-Process | Where-Object { ($_.ProcessName -like '*godot*' -or $_.ProcessName -like 'The Wall*' -or $_.ProcessName -like 'TheWall*') -and $_.Id -ne $script:mine } }
function Other { Games | Where-Object { -not (Ours $_.Id) -and -not (Gone $_.Id) } }
function Sweep { Games | Where-Object { Ours $_.Id } | ForEach-Object { Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue } }
function Guard($idle) {
  if (Other) { Write-Output 'STOP: a Godot or the game is open'; exit 3 }
  if ([Idle]::Secs() -lt $idle) { Write-Output "STOP: someone used the PC $([int][Idle]::Secs()) s ago"; exit 6 }
}
if (-not (Test-Path $godot)) { Write-Output "STOP: no Godot at $godot"; exit 4 }
if (Test-Path $tmp) { Write-Output "STOP: $tmp exists already"; exit 5 }
Guard 600
$before = (Get-ChildItem $realUser -File | Where-Object { $_.Name -like 'save_*' -or $_.Name -like 'settings*' } | Get-FileHash).Hash -join ','
$tmpUser = Join-Path $tmp 'Godot\app_userdata\The Wall'
New-Item -ItemType Directory -Force $tmpUser, (Join-Path $tmp 'out') | Out-Null
robocopy $realUser $tmpUser /E /XD ziva ziva_cef_profile_156 ziva_cef_profile_156-2 logs objectdb_snapshots /XF ziva* /NFL /NDL /NJH /NJS | Out-Null
$ErrorActionPreference = 'Continue'
git clone -q --no-checkout $proj $copy
git -C $copy fetch -q https://github.com/No-uhhh23/The-Wall.git claude/project-thread-jg1wfz
git -C $copy checkout -q --detach $commit
$ErrorActionPreference = 'Stop'
$head = git -C $copy rev-parse HEAD
Write-Output "copy at $head"
if (-not (Test-Path (Join-Path $copy 'tests\part_cost.gd'))) { Write-Output 'STOP: the copy has no part_cost.gd'; exit 7 }
# files git does not carry, and the import cache (new files only)
if (Test-Path (Join-Path $proj 'models\lily\lily.vrm')) { robocopy (Join-Path $proj 'models\lily') (Join-Path $copy 'models\lily') *.vrm /XC /XN /XO /NFL /NDL /NJH /NJS | Out-Null }
robocopy (Join-Path $proj '.godot') (Join-Path $copy '.godot') /E /XD editor shader_cache /NFL /NDL /NJH /NJS | Out-Null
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
  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force; $p.WaitForExit(20000) | Out-Null; Write-Output "$name STOPPED: $why" }
  $script:mine = 0
  Sweep
  Write-Output ("== {0}: {1:n0} s" -f $name, ((Get-Date) - $t).TotalSeconds)
  if ($why -ne 'time limit') { throw $why }
  Select-String -Path $o, "$o.err" -Pattern '^PART|\[stall\]|Startup PSO|Invalid Vulkan|SCRIPT ERROR|ERROR:.*([Ss]hader|[Cc]ompositor|[Tt]exture|[Uu]niform)' | ForEach-Object { $_.Line }
}
$q = '"' + $copy + '"'
$part = @('--rendering-driver', 'vulkan', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--path', $q, '--script', 'res://tests/part_cost.gd')
$ov = Join-Path $copy 'override.cfg'
$own = Join-Path $tmp 'TheWallPartsTest'   # APPDATA points at $tmp, so the test's own user folder lands here
$app = "[application]`r`n`r`nconfig/use_custom_user_dir=true`r`nconfig/custom_user_dir_name=`"TheWallPartsTest`"`r`n"
if (Test-Path $ov) { $env:APPDATA = $oldApp; Write-Output 'STOP: the copy has an override.cfg of its own'; exit 8 }
try {
  Go 'import' 900 @('--headless', '--path', $q, '--import')
  # from here an own, empty user folder with only the settings in it, so the quality is Noah's
  New-Item -ItemType Directory -Force $own | Out-Null
  Copy-Item (Join-Path $tmpUser 'settings.cfg') $own
  Set-Content -Path $ov -Encoding ascii -Value $app
  Go 'base_warm' 1500 ($part + '--' + '--base')         # fills the pipeline store, not counted
  if ($args[2] -eq 'more') {
    Go 'more_town' 2400 ($part + '--' + '--more' + '--only=town')
    Go 'more_beyond' 2400 ($part + '--' + '--more' + '--only=beyond')
  } else {
    Go 'base_1' 900 ($part + '--' + '--base')
    Go 'base_2' 900 ($part + '--' + '--base')
    Go 'parts_town' 2400 ($part + '--' + '--only=town')
    Go 'parts_beyond' 2400 ($part + '--' + '--only=beyond')
  }
} catch { Write-Output "ENDED EARLY: $_" } finally {
  $env:APPDATA = $oldApp
  if (Test-Path $ov) { Remove-Item $ov }                    # both made above, in the test folder only
  $shots = Get-ChildItem $own -Recurse -Directory -Filter shots -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($shots) { Copy-Item -Recurse $shots.FullName (Join-Path $tmp 'out\shots') }
  if (Test-Path $own) { Remove-Item -Recurse -Force $own }
}
$after = (Get-ChildItem $realUser -File | Where-Object { $_.Name -like 'save_*' -or $_.Name -like 'settings*' } | Get-FileHash).Hash -join ','
Write-Output ('saves and settings unchanged: ' + ($before -eq $after))
Write-Output "logs in $tmp\out"
