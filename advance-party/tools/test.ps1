param(
	[string]$Godot = "G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe",
	[string]$Suite = "",
	[string]$Only = "",
	[switch]$SkipImport
)

# Runs the import pass (so new class_name files are known), then tests/run_core.gd headless.
# Prints the runner's last two lines and exits with its result.

$project = Split-Path -Parent $PSScriptRoot

if (-not $SkipImport) {
	$impOut = [System.IO.Path]::GetTempFileName()
	$impErr = [System.IO.Path]::GetTempFileName()
	$imp = Start-Process -FilePath $Godot -ArgumentList @("--headless", "--path", "`"$project`"", "--import") `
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
$godotArgs = @("--headless", "--path", "`"$project`"", "-s", "tests/run_core.gd")
$user = @()
if ($Suite -ne "") { $user += "--suite=$Suite" }
if ($Only -ne "") { $user += "--only=$Only" }
if ($user.Count -gt 0) { $godotArgs += @("--") + $user }

$p = Start-Process -FilePath $Godot -ArgumentList $godotArgs -Wait -NoNewWindow -PassThru `
	-RedirectStandardOutput $out -RedirectStandardError $err
$lines = @(Get-Content -Path $out | Where-Object { $_ -ne "" })
$errLines = @(Get-Content -Path $err | Where-Object { $_ -ne "" })
Remove-Item $out, $err -ErrorAction SilentlyContinue

$lines | Where-Object { $_ -like "FAIL*" } | ForEach-Object { Write-Host $_ }
if ($lines.Count -ge 2) {
	$lines[($lines.Count - 2)..($lines.Count - 1)] | ForEach-Object { Write-Host $_ }
} else {
	$lines | ForEach-Object { Write-Host $_ }
	$errLines | Select-Object -First 20 | ForEach-Object { Write-Host $_ }
}

$passed = $lines -contains "TEST RESULT: PASS"
if ($p.ExitCode -ne 0 -or -not $passed) { exit 1 }
exit 0
