# Runs headless Godot spikes with a per-spike time limit. A spike passes when Godot exits 0
# and prints "SPIKE RESULT: PASS". Build the C# project first; this script does not build.
param(
    [string]$Godot = $(if ($env:GODOT_BIN) { $env:GODOT_BIN } else { 'G:/Godot/Godot_v4.6.2-stable_mono_win64/Godot_v4.6.2-stable_mono_win64_console.exe' }),
    [string[]]$Spikes = @(
        'action_catalog', 'action_execution', 'skill_outcome', 'spell_outcome', 'class_bomb_results',
        'spell_isolation', 'character_construction', 'charge_query', 'encounter_lifecycle',
        'turn_rows', 'combat_events', 'combat_components', 'spatial_rules', 'spell_coverage',
        'screen_reader', 'screen_plan', 'party_walk', 'field_segment', 'field_cutaway', 'field_cutaway_walk', 'field_gates', 'field_story', 'story_walk', 'dungeon_walk', 'field_roam', 'prop_model', 'title_menu', 'autobattle', 'story_autobattle'),
    [int]$TimeoutSeconds = 300,
    [string]$LogDir = (Join-Path ([IO.Path]::GetTempPath()) 'ungilded-spikes')
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
if (-not (Test-Path $Godot)) { throw "Godot executable not found: $Godot. Set GODOT_BIN or pass -Godot." }
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

$failed = @()
foreach ($spike in $Spikes) {
    $log = Join-Path $LogDir "$spike.log"
    $out = Join-Path $LogDir "$spike.out.txt"
    $err = Join-Path $LogDir "$spike.err.txt"
    $arguments = @('--path', "`"$project`"", '--headless', '--log-file', "`"$log`"", "res://scenes/dev/${spike}_spike.tscn")
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process -FilePath $Godot -ArgumentList $arguments -NoNewWindow -PassThru `
        -RedirectStandardOutput $out -RedirectStandardError $err
    $null = $process.Handle
    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        $process.Kill()
        $failed += $spike
        Write-Host ("TIMEOUT {0} after {1} s" -f $spike, $TimeoutSeconds)
        continue
    }
    $process.WaitForExit()
    $passed = Select-String -Path $out -Pattern 'SPIKE RESULT: PASS' -SimpleMatch -Quiet
    $status = if ($process.ExitCode -eq 0 -and $passed) { 'PASS' } else { 'FAIL' }
    if ($status -eq 'FAIL') { $failed += $spike }
    Write-Host ("{0} {1} exit={2} {3:N1} s" -f $status, $spike, $process.ExitCode, $watch.Elapsed.TotalSeconds)
}

Write-Host ("{0} of {1} spikes passed. Logs: {2}" -f ($Spikes.Count - $failed.Count), $Spikes.Count, $LogDir)
if ($failed.Count -gt 0) {
    Write-Host ("Failed: {0}" -f ($failed -join ', '))
    exit 1
}
