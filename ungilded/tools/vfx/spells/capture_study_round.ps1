param(
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Round,
    [switch]$Side,
    [switch]$Chain,
    [switch]$Lit,
    [ValidateSet('electric-arc', 'void-warp', 'ignition')][string]$Spell
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path 'ungilded').Path
$runtime = Join-Path $project '.godot/cleric-final-runtime'
$output = Join-Path $project ".godot/spell_vfx_shots/$Round"
$source = Join-Path $runtime '.godot/spell_vfx_shots/occlusion'
$label = $Round
$arguments = @('--occlusion-vfx-test', '--study', '--dense')
if ($Spell) { $arguments += "--spell=$Spell" }
if ($Side) {
    $source = Join-Path $source 'side'
    $output = Join-Path $output 'side'
    $label += '-side'
    $arguments += '--side'
}
if ($Chain) {
    $output = Join-Path $output 'chain'
    $label += '-chain'
    $arguments += '--chain'
}
if ($Lit) {
    $source = Join-Path $source 'lit'
    $output = Join-Path $output 'lit'
    $label += '-lit'
    $arguments += '--lit'
}
$log = Join-Path $project ".godot/$label.out.txt"
$engineLog = Join-Path $project ".godot/$label-engine.log"
$recipes = Join-Path $output 'recipes'
New-Item -ItemType Directory -Path $recipes -Force | Out-Null
Copy-Item ungilded/tools/vfx/spells/*.gd $recipes
Copy-Item ungilded/assets/shaders/vfx/spell_*.gdshader $recipes
& 'G:/Godot/Godot_v4.6.2-stable_mono_win64/Godot_v4.6.2-stable_mono_win64_console.exe' --path $runtime --position -4000,-4000 --resolution 1600x900 --fixed-fps 60 --log-file $engineLog res://scenes/dev/spell_vfx_range.tscn -- @arguments *> $log
if ($LASTEXITCODE -ne 0) { throw "Godot failed: $log" }
if (-not (Select-String -LiteralPath $log -SimpleMatch 'SPELL VFX RESULT: PASS')) { throw "Missing PASS: $log" }
if (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR:|ERROR:') { throw "Runtime error: $log" }
New-Item -ItemType Directory -Path $output -Force | Out-Null
$captureSpells = if ($Spell) { @($Spell) } else { @('electric-arc', 'void-warp', 'ignition') }
foreach ($captureSpell in $captureSpells) {
    Get-ChildItem -LiteralPath $source -Filter "$captureSpell-*.png" | Copy-Item -Destination $output
    Copy-Item -LiteralPath "$source/$captureSpell-motion" -Destination $output -Recurse -Force
}
if (-not $Side -and -not $Spell) {
    python ungilded/tools/vfx/spells/make_study_sheets.py $output
    if ($LASTEXITCODE -ne 0) { throw 'Contact sheet failed' }
}
python ungilded/tools/vfx/spells/make_motion_preview.py $output
if ($LASTEXITCODE -ne 0) { throw 'Motion preview failed' }
Write-Output "CAPTURE PASS: $output"
