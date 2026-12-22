param(
	[string]$Godot = "G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe",
	[string]$Only = "",
	[switch]$SkipImport
)

# Runs an import pass (so new class_name files are known), then tests/run_tests.gd headless.
# Prints FAIL lines and the summary, and exits 0 on pass.

$project = Split-Path -Parent $PSScriptRoot

if (-not $SkipImport) {
	$impOut = [System.IO.Path]::GetTempFileName()
	$impErr = [System.IO.Path]::GetTempFileName()
	$imp = Start-Process -FilePath $Godot -ArgumentList "--headless --path `"$project`" --import" `
		-Wait -NoNewWindow -PassThru -RedirectStandardOutput $impOut -RedirectStandardError $impErr
	$impLines = @(Get-Content -Path $impErr | Where-Object { $_ -match "ERROR" })
	Remove-Item $impOut, $impErr -ErrorAction SilentlyContinue
	if ($imp.ExitCode -ne 0) {
		Write-Host "import pass failed with exit code $($imp.ExitCode)"
		$impLines | Select-Object -First 20 | ForEach-Object { Write-Host $_ }
		exit 1
	}
}

$out = [System.IO.Path]::GetTempFileName()
$err = [System.IO.Path]::GetTempFileName()
$argLine = "--headless --path `"$project`" -s res://tests/run_tests.gd"
if ($Only -ne "") { $argLine += " -- --only=$Only" }
$p = Start-Process -FilePath $Godot -ArgumentList $argLine -Wait -NoNewWindow -PassThru `
	-RedirectStandardOutput $out -RedirectStandardError $err
$lines = @(Get-Content -Path $out | Where-Object { $_ -ne "" })
$errLines = @(Get-Content -Path $err | Where-Object { $_ -match "ERROR|SCRIPT" })
Remove-Item $out, $err -ErrorAction SilentlyContinue

$lines | Where-Object { $_ -like "FAIL*" -or $_ -like "*checks*" -or $_ -like "TEST RESULT*" } | ForEach-Object { Write-Host $_ }
$errLines | Select-Object -First 20 | ForEach-Object { Write-Host $_ }

if ($p.ExitCode -ne 0 -or -not ($lines -contains "TEST RESULT: PASS")) { exit 1 }
exit 0
