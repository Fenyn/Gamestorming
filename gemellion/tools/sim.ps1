param(
	[int]$Duels = 200,
	[int]$Seed = 1,
	[string]$Classes = "mason,fencer",
	[string]$Players = "ai",
	[int]$Shards = 1,
	[string]$Godot = "G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe"
)

if ($Shards -lt 1) {
	Write-Host "-Shards must be at least 1"
	exit 1
}
if ($Shards -gt 6) {
	Write-Host "-Shards is at most 6 (one Godot process per shard)"
	exit 1
}

$project = Split-Path -Parent $PSScriptRoot
$reports = Join-Path $project "reports\sim"
New-Item -ItemType Directory -Force -Path $reports | Out-Null
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$work = Join-Path ([System.IO.Path]::GetTempPath()) ("gemellion-sim-" + $stamp)
New-Item -ItemType Directory -Force -Path $work | Out-Null

$procs = @()
$states = @()
for ($i = 0; $i -lt $Shards; $i++) {
	$state = Join-Path $work "shard$i.json"
	$out = Join-Path $work "shard$i.out"
	$err = Join-Path $work "shard$i.err"
	$godotArgs = @("--headless", "--path", "`"$project`"", "-s", "tests/sim/run_sim.gd", "--",
		"--duels=$Duels", "--seed=$Seed", "--classes=$Classes", "--players=$Players",
		"--shard=$i/$Shards", "--json=`"$state`"", "--quiet")
	$p = Start-Process -FilePath $Godot -ArgumentList $godotArgs -NoNewWindow -PassThru `
		-RedirectStandardOutput $out -RedirectStandardError $err
	$null = $p.Handle
	$procs += [pscustomobject]@{ Process = $p; Out = $out; Err = $err; Index = $i }
	$states += $state
}

$failed = $false
foreach ($entry in $procs) {
	$entry.Process.WaitForExit()
	if ($entry.Process.ExitCode -ne 0) {
		$failed = $true
		Write-Host "shard $($entry.Index) failed with exit code $($entry.Process.ExitCode)"
		Get-Content -Path $entry.Err | ForEach-Object { Write-Host $_ }
	}
}
if ($failed) {
	exit 1
}

$mergedJson = Join-Path $reports "sim-$stamp.json"
$mergedText = Join-Path $reports "sim-$stamp.txt"
$out = Join-Path $work "merge.out"
$err = Join-Path $work "merge.err"
$mergeArgs = @("--headless", "--path", "`"$project`"", "-s", "tests/sim/merge_sim.gd", "--",
	"--in=`"$($states -join ',')`"", "--json=`"$mergedJson`"")
$m = Start-Process -FilePath $Godot -ArgumentList $mergeArgs -Wait -NoNewWindow -PassThru `
	-RedirectStandardOutput $out -RedirectStandardError $err
if ($m.ExitCode -ne 0) {
	Write-Host "merge failed with exit code $($m.ExitCode)"
	Get-Content -Path $err | ForEach-Object { Write-Host $_ }
	exit 1
}

$lines = @(Get-Content -Path $out | Where-Object { $_ -ne "" -and -not $_.StartsWith("Godot Engine") })
$lines | ForEach-Object { Write-Host $_ }
$lines | Set-Content -Path $mergedText -Encoding UTF8
Write-Host "saved $mergedText"
Write-Host "saved $mergedJson"
Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
exit 0
