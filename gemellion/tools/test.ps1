param(
	[string]$Godot = "G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe",
	[string]$Suite = ""
)

$project = Split-Path -Parent $PSScriptRoot
$runners = @("tests/run_core.gd")
$failed = $false

foreach ($runner in $runners) {
	$out = [System.IO.Path]::GetTempFileName()
	$err = [System.IO.Path]::GetTempFileName()
	$godotArgs = @("--headless", "--path", "`"$project`"", "-s", $runner)
	if ($Suite -ne "") {
		$godotArgs += @("--", "--suite=$Suite")
	}
	$p = Start-Process -FilePath $Godot -ArgumentList $godotArgs `
		-Wait -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
	$lines = @(Get-Content -Path $out | Where-Object { $_ -ne "" })
	Remove-Item $out, $err -ErrorAction SilentlyContinue
	Write-Host "== $runner"
	if ($lines.Count -ge 2) {
		$lines[($lines.Count - 2)..($lines.Count - 1)] | ForEach-Object { Write-Host $_ }
	} else {
		$lines | ForEach-Object { Write-Host $_ }
	}
	$passed = $lines -contains "TEST RESULT: PASS"
	if ($p.ExitCode -ne 0 -or -not $passed) {
		$failed = $true
	}
}

if ($failed) { exit 1 }
exit 0
