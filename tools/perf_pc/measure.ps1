# Runs a measuring script on the PC in short pieces, in a test folder an earlier run left in %TEMP% (its COPY of the game
# and of the user folder, so with Noah's settings). Another Godot opened meanwhile (the other game's updates do that)
# ends the piece at hand; it is run again once no Godot has been open for 3 minutes. Someone at the PC ends everything.
# Args: godot.exe, folder in %TEMP%, branch, commit, test script (res://tests/...), pattern of the lines to print,
#       pieces "name=arguments;name=engine flags|arguments" (the first one warms up), hours until it gives up,
#       and if wanted lines for an override.cfg in the test copy, "[section];key=value" (taken away again at the end)
# Never writes in the real project or the real user folder. Stops only the Godot it started itself.
$ErrorActionPreference = 'Stop'
function Say($lines) { foreach ($l in $lines) { [Console]::Out.WriteLine($l) } }      # past the pipeline, so a function can answer as well
$godot = $args[0]; $dir = $args[1]; $branch = $args[2]; $commit = $args[3]; $test = $args[4]; $want = $args[5]; $pieces = $args[6]; $until = (Get-Date).AddHours([double]$args[7]); $over = $args[8]
if ($dir -notmatch '^the-wall-[a-z0-9-]+$') { Say "STOP: odd folder name $dir"; exit 10 }
$proj = 'C:\Users\noahm\OneDrive\Documents\the-wall'
$realUser = Join-Path $env:APPDATA 'Godot\app_userdata\The Wall'
$tmp = Join-Path $env:TEMP $dir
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
function Ours($id) { $c = (Get-CimInstance Win32_Process -Filter "ProcessId=$id" -ErrorAction SilentlyContinue); $c -and $c.Name -like '*godot*' -and ($c.CommandLine -like "*\$dir\*" -or $c.CommandLine -like "*/$dir/*") }
function Gone($id) { -not (Get-Process -Id $id -ErrorAction SilentlyContinue) }
function Games { Get-Process | Where-Object { ($_.ProcessName -like '*godot*' -or $_.ProcessName -like 'The Wall*' -or $_.ProcessName -like 'TheWall*') -and $_.Id -ne $script:mine } }
function Other { Games | Where-Object { -not (Ours $_.Id) -and -not (Gone $_.Id) } }
function Sweep { Games | Where-Object { Ours $_.Id } | ForEach-Object { Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue } }
function Guard($idle) {
  if (Other) { Say 'STOP: a Godot or the game is open'; exit 3 }
  if ([Idle]::Secs() -lt $idle) { Say "STOP: someone used the PC $([int][Idle]::Secs()) s ago"; exit 6 }
}
if (-not (Test-Path $godot)) { Say "STOP: no Godot at $godot"; exit 4 }
if (-not (Test-Path (Join-Path $copy 'project.godot'))) { Say "STOP: no $copy, it must be there already"; exit 5 }
Guard 600
$before = (Get-ChildItem $realUser -File | Where-Object { $_.Name -like 'save_*' -or $_.Name -like 'settings*' } | Get-FileHash).Hash -join ','
$tmpUser = Join-Path $tmp 'Godot\app_userdata\The Wall'
if (-not (Test-Path (Join-Path $tmpUser 'vulkan'))) { Say 'STOP: no copied store'; exit 9 }
$ErrorActionPreference = 'Continue'
git -C $copy fetch -q https://github.com/No-uhhh23/The-Wall.git $branch
git -C $copy checkout -q --detach $commit
$ErrorActionPreference = 'Stop'
$head = git -C $copy rev-parse HEAD
Say "copy at $head"
if (-not (Test-Path (Join-Path $copy $test.Substring(6)))) { Say "STOP: the copy has no $test"; exit 7 }
$oldApp = $env:APPDATA; $env:APPDATA = $tmp
function Quiet {      # no other Godot for 3 minutes, and nobody at the PC
  $since = Get-Date
  while (((Get-Date) - $since).TotalSeconds -lt 180) {
    if ((Get-Date) -gt $until) { throw 'out of time' }
    if ([Idle]::Secs() -lt 120) { throw 'someone is using the PC' }
    if (Other) { $since = Get-Date }
    Start-Sleep 3
  }
}
function Go($name, $secs, [string[]]$a) {
  for ($try = 1; $try -le 8; $try++) {
    Quiet
    if (Once $name $secs $a) { return }
  }
  Say "$name GIVEN UP after 8 tries"
}
function Once($name, $secs, [string[]]$a) {
  $o = Join-Path $tmp "out\$name.log"; $t = Get-Date
  $p = Start-Process $godot -ArgumentList $a -WorkingDirectory $copy -PassThru -RedirectStandardOutput $o -RedirectStandardError "$o.err"
  $script:mine = $p.Id; $why = 'time limit'
  while (-not $p.HasExited -and ((Get-Date) - $t).TotalSeconds -lt $secs) {
    Start-Sleep 2
    if ([Idle]::Secs() -lt 4) { $why = 'someone is using the PC'; break }
    if (Other) { $why = 'another Godot was opened'; break }
  }
  if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force; $p.WaitForExit(20000) | Out-Null; Say "$name STOPPED: $why" }
  $script:mine = 0
  Sweep
  Say ("== {0}: {1:n0} s" -f $name, ((Get-Date) - $t).TotalSeconds)
  if ($why -eq 'someone is using the PC') { throw $why }
  if ($why -ne 'time limit') { return $false }
  Say (Select-String -Path $o, "$o.err" -Pattern "$want|Startup PSO|Invalid Vulkan|SCRIPT ERROR|self_list|main watch" | Select-Object -First 2000 | ForEach-Object { $_.Line })
  return $true
}
$q = '"' + $copy + '"'
$run = @('--rendering-driver', 'vulkan', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--path', $q)
$ov = Join-Path $copy 'override.cfg'
if (Test-Path $ov) { $env:APPDATA = $oldApp; Say 'STOP: the copy has an override.cfg of its own'; exit 8 }
try {
  if ($over) { Set-Content -Path $ov -Encoding ascii -Value ($over -split ';') }
  Go 'import' 900 @('--headless', '--path', $q, '--import')
  foreach ($piece in $pieces -split ';') {
    $n, $with = $piece -split '=', 2
    $flags = @()
    if ($with.Contains('|')) { $f, $with = $with -split '\|', 2; $flags = @($f.Trim() -split '\s+') }
    Go $n.Trim() 900 ($run + $flags + @('--script', $test, '--') + @($with.Trim() -split '\s+'))
  }
} catch { Say "ENDED EARLY: $_" } finally {
  $env:APPDATA = $oldApp
  if (Test-Path $ov) { Remove-Item $ov }      # made above, in the test folder only
}
$after = (Get-ChildItem $realUser -File | Where-Object { $_.Name -like 'save_*' -or $_.Name -like 'settings*' } | Get-FileHash).Hash -join ','
Say ('saves and settings unchanged: ' + ($before -eq $after))
Say "logs in $tmp\out"
