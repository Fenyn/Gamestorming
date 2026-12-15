param(
	[Parameter(Position = 0)][string]$Command = "",
	[Parameter(Position = 1)][string]$Id = ""
)

$ErrorActionPreference = "Stop"
$project = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$godot = $env:GODOT_BIN
if (-not $godot) {
	$godot = "G:\Godot\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe"
}

function Invoke-Tool([string]$Script, [string[]]$ToolArgs) {
	$all = @("--headless", "--path", $project, "-s", "res://tools/world/$Script")
	if ($ToolArgs.Count -gt 0) { $all += "--"; $all += $ToolArgs }
	& $godot @all | Out-Host
	return $LASTEXITCODE
}

function Show-Diff([string]$A, [string]$B, [string]$NameA, [string]$NameB) {
	$al = $A.Split("`n")
	$bl = $B.Split("`n")
	Write-Host "--- $NameA"
	Write-Host "+++ $NameB"
	$count = [Math]::Max($al.Count, $bl.Count)
	for ($i = 0; $i -lt $count; $i++) {
		$x = if ($i -lt $al.Count) { $al[$i] } else { $null }
		$y = if ($i -lt $bl.Count) { $bl[$i] } else { $null }
		if ($x -ne $y) {
			Write-Host "@@ line $($i + 1) @@"
			if ($null -ne $x) { Write-Host "-$x" }
			if ($null -ne $y) { Write-Host "+$y" }
		}
	}
}

function Need-Id {
	if (-not $Id) { Write-Host "usage: screens.ps1 $Command <id>"; exit 2 }
}

switch ($Command) {
	"palette" {
		exit (Invoke-Tool "build_palette.gd" @())
	}
	"paint" {
		Need-Id
		exit (Invoke-Tool "paint_screen.gd" @("res://assets/world/screens/$Id.txt"))
	}
	"dump" {
		Need-Id
		exit (Invoke-Tool "dump_screen.gd" @("res://scenes/world/screens/$Id.tscn"))
	}
	"check" {
		$tempRel = ".godot/screen_check"
		$tempDir = Join-Path $project $tempRel
		New-Item -ItemType Directory -Force $tempDir | Out-Null
		$inputs = Get-ChildItem (Join-Path $project "assets\world\screens") -Filter *.txt
		foreach ($file in $inputs) {
			$name = $file.BaseName
			$scene = "res://$tempRel/$name.tscn"
			$dumped = Join-Path $tempDir "$name.txt"
			if (Test-Path $dumped) { Remove-Item $dumped }
			$code = Invoke-Tool "paint_screen.gd" @($file.FullName, $scene)
			if ($code -ne 0) { Write-Host "SCREENS: FAIL paint $name"; exit 1 }
			$code = Invoke-Tool "dump_screen.gd" @($scene, $dumped)
			if ($code -ne 0) { Write-Host "SCREENS: FAIL dump $name"; exit 1 }
			$want = [IO.File]::ReadAllText($file.FullName).Replace("`r`n", "`n")
			$got = [IO.File]::ReadAllText($dumped).Replace("`r`n", "`n")
			if ($want -ne $got) {
				Write-Host "SCREENS: FAIL $name"
				Show-Diff $want $got "picture" "round trip"
				exit 1
			}
			$real = Join-Path $project "scenes\world\screens\$name.tscn"
			if (-not (Test-Path $real)) { Write-Host "SCENE MISSING $name"; exit 1 }
			$realDump = Join-Path $tempDir "$name.scene.txt"
			if (Test-Path $realDump) { Remove-Item $realDump }
			$code = Invoke-Tool "dump_screen.gd" @("res://scenes/world/screens/$name.tscn", $realDump)
			if ($code -ne 0) { Write-Host "SCREENS: FAIL dump scene $name"; exit 1 }
			$sceneText = [IO.File]::ReadAllText($realDump).Replace("`r`n", "`n")
			if ($want -ne $sceneText) {
				Write-Host "SCENE DRIFT $name"
				Show-Diff $want $sceneText "picture" "scene"
				exit 1
			}
		}
		$planOut = & $godot --headless --path $project res://scenes/dev/screen_plan_spike.tscn
		$planExit = $LASTEXITCODE
		$planOut | Where-Object { $_ -match "SCREEN PLAN|SPIKE RESULT|pending|PENDING" } | ForEach-Object { Write-Host $_ }
		if ($planExit -ne 0 -or ($planOut -match "SCREEN PLAN: FAIL")) { Write-Host "SCREENS: FAIL plan"; exit 1 }
		$code = Invoke-Tool "check_links.gd" @()
		if ($code -ne 0) { Write-Host "SCREENS: FAIL links"; exit 1 }
		Write-Host "SCREENS: PASS"
		exit 0
	}
	default {
		Write-Host "usage: screens.ps1 palette | paint <id> | dump <id> | check"
		exit 2
	}
}
