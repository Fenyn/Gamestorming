param(
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$Round,
    [Parameter(Mandatory)][ValidateSet('elemental', 'sacred', 'arcane', 'ranked')][string]$Group,
    [ValidateSet('normal', 'side', 'lit')][string]$View = 'normal',
    [ValidatePattern('^[a-z0-9-]+$')][string]$Spell,
    [switch]$Wall,
    [switch]$Line
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path 'ungilded').Path
$runtime = Join-Path $project '.godot/cleric-final-runtime'
$output = Join-Path $project ".godot/spell_vfx_shots/$Round/$Group/$View"
$source = Join-Path $runtime ".godot/spell_vfx_shots/occlusion/coverage/$Group"
$arguments = @('--occlusion-vfx-test', "--coverage=$Group", '--dense')
if ($View -ne 'normal') { $source = Join-Path $source $View; $arguments += "--$View" }
if ($Spell) { $arguments += "--spell=$Spell" }
$label = "$Round-$Group-$View"
if ($Spell) { $label += "-$Spell" }
if ($Wall) {
    $arguments += '--wall'
    $output = Join-Path $output 'wall'
    $label += '-wall'
}
if ($Line) {
    $arguments += '--line'
    $output = Join-Path $output 'line'
    $label += '-line'
}
$log = Join-Path $project ".godot/$label.out.txt"
$recipes = Join-Path $output 'recipes'
New-Item -ItemType Directory -Force $recipes | Out-Null
Copy-Item ungilded/tools/vfx/spells/*.gd $recipes
Copy-Item ungilded/assets/shaders/vfx/spell_*.gdshader $recipes
Copy-Item -LiteralPath @('ungilded/scripts/fx/SpellVfxCatalog.cs', 'ungilded/scripts/fx/SpellVfxPlan.cs',
    'ungilded/scripts/fx/SpellVfxPaths.cs', 'ungilded/scripts/fx/StockSpellFx.cs') -Destination $recipes
& 'G:/Godot/Godot_v4.6.2-stable_mono_win64/Godot_v4.6.2-stable_mono_win64_console.exe' --path $runtime --position -4000,-4000 --resolution 1600x900 --fixed-fps 60 --log-file (Join-Path $project ".godot/$label-engine.log") res://scenes/dev/spell_vfx_range.tscn -- @arguments *> $log
if ($LASTEXITCODE -ne 0) { throw "Godot failed: $log" }
if (-not (Select-String -LiteralPath $log -SimpleMatch 'SPELL VFX RESULT: PASS')) { throw "Missing PASS: $log" }
if (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR:|ERROR:') { throw "Runtime error: $log" }
$spells = switch ($Group) {
    elemental { @('frostbite', 'caustic-blast', 'spout', 'scatter-scree', 'tangle-vine', 'grease') }
    sacred { @('divine-lance', 'heal', 'shield', 'guidance', 'runic-weapon', 'sacred-beasts') }
    arcane { @('force-barrage', 'slashing-gust', 'haunting-hymn', 'fear', 'grim-tendrils', 'breathe-fire') }
    ranked { @('blazing-bolt', 'splinter-volley', 'noise-blast', 'fireball', 'lightning-bolt', 'slow', 'holy-light',
        'admonishing-ray', 'bone-spray', 'agonizing-despair', 'force-bolt', 'freeplay-sudden-bolt', 'crashing-wave',
        'blistering-invective', 'stupefy', 'sudden-blight', 'spirit-link', 'preset-heal', 'freeplay-harm') }
}
if ($Spell) { $spells = @($Spell) }
foreach ($captureSpell in $spells) {
    Get-ChildItem -LiteralPath $source -Filter "$captureSpell-*.png" | Copy-Item -Destination $output
    Copy-Item -LiteralPath "$source/$captureSpell-motion" -Destination $output -Recurse -Force
}
python ungilded/tools/vfx/spells/make_coverage_previews.py $output
if ($LASTEXITCODE -ne 0) { throw 'Preview creation failed' }
Write-Output "CAPTURE PASS: $output"
