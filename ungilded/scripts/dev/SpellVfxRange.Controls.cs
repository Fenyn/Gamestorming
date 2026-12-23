using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Spellcasting;
using Ungilded.Fx;

namespace Ungilded.Dev;

public partial class SpellVfxRange
{
    [Export] public Control AutoControls { get; set; } = null!;
    [Export] public LineEdit Search { get; set; } = null!;
    [Export] public OptionButton SpellChoice { get; set; } = null!;
    [Export] public OptionButton VariantChoice { get; set; } = null!;
    [Export] public Button CastButton { get; set; } = null!;
    [Export] public CheckButton RepeatButton { get; set; } = null!;
    [Export] public CheckButton HitButton { get; set; } = null!;
    [Export] public Label AutoAim { get; set; } = null!;
    [Export] public Button LabButton { get; set; } = null!;
    [Export(PropertyHint.File, "*.tscn")] public string LabScenePath { get; set; } = "";
    [Export] public double RepeatDelay { get; set; } = 3;
    private readonly List<SpellCastAction> _rangeSpells = new();
    private readonly List<SpellCastAction> _filteredSpells = new();
    private bool _casting;
    private bool _leaving;
    private double _repeatRemaining;
    private bool AutoMode => !OS.GetCmdlineUserArgs().Any(arg => arg is "--spell-vfx-test"
        or "--rank1-vfx-test" or "--layered-vfx-test" or "--occlusion-vfx-test" or "--hd-vfx-test");

    private void SetupControls()
    {
        AutoControls.Visible = AutoMode;
        if (!AutoMode) return;
        _rangeSpells.AddRange(SpellVfxCatalog.SpellIds.Select(RangeSpell)
            .DistinctBy(spell => spell.SpellId).OrderBy(spell => spell.ActionName));
        Search.TextChanged += _ => FilterSpells();
        SpellChoice.ItemSelected += _ => SelectSpell();
        VariantChoice.ItemSelected += _ => { RepeatButton.ButtonPressed = false; };
        CastButton.Pressed += async () => await CastSelected();
        RepeatButton.Toggled += enabled => { if (enabled) _repeatRemaining = 0; };
        LabButton.Pressed += () => GetTree().ChangeSceneToFile(LabScenePath);
        FilterSpells();
        var initial = _filteredSpells.FindIndex(s => s.SpellId == "electric-arc");
        if (initial >= 0) { SpellChoice.Select(initial); SelectSpell(); }
    }

    public override void _Process(double delta)
    {
        if (!AutoMode || _casting || !RepeatButton.ButtonPressed) return;
        _repeatRemaining -= delta;
        if (_repeatRemaining <= 0) _ = CastSelected();
    }

    private string HeroFor(SpellCastAction spell) => _casters.FirstOrDefault(c =>
        spell.Spell.Traditions.Contains(c.Spellcasting!.PrimaryTradition))?.Id ?? "tharr";

    private SpellCastAction? SelectedSpell => SpellChoice.Selected >= 0
        && SpellChoice.Selected < _filteredSpells.Count ? _filteredSpells[SpellChoice.Selected] : null;

    private void FilterSpells()
    {
        string? previous = SelectedSpell?.SpellId;
        _filteredSpells.Clear(); SpellChoice.Clear();
        foreach (var spell in _rangeSpells.Where(s => s.ActionName.Contains(Search.Text, StringComparison.OrdinalIgnoreCase)
            || s.SpellId.Contains(Search.Text, StringComparison.OrdinalIgnoreCase)))
        {
            _filteredSpells.Add(spell);
            string rank = spell.Spell.IsCantrip ? "Cantrip" : $"Rank {spell.Spell.SpellLevel}";
            SpellChoice.AddItem($"{spell.ActionName}   /   {rank}");
        }
        int selected = _filteredSpells.FindIndex(s => s.SpellId == previous);
        if (_filteredSpells.Count > 0) SpellChoice.Select(Math.Max(0, selected));
        SelectSpell();
    }

    private void SelectSpell()
    {
        RepeatButton.ButtonPressed = false;
        VariantChoice.Clear();
        CastButton.Disabled = SelectedSpell == null || _casting;
        if (SelectedSpell is not { } spell) { Status.Text = "No matching spells"; return; }
        var caster = _casters.First(c => c.Id == HeroFor(spell));
        var variants = SpellVariantRules.Available(spell, caster);
        if (variants.Count == 0) VariantChoice.AddItem("Standard cast", -1);
        else for (int i = 0; i < variants.Count; i++) VariantChoice.AddItem(variants[i].Label, i);
        VariantChoice.Select(0);
        Status.Text = $"{_rangeSpells.Count} spells  /  Level 6  /  {caster.Name} ({caster.Spellcasting!.PrimaryTradition})";
        AutoAim.Text = "Auto-targets";
    }

    private void SetCasting(bool busy)
    {
        _casting = busy;
        CastButton.Disabled = busy || SelectedSpell == null;
        SpellChoice.Disabled = busy; VariantChoice.Disabled = busy;
        Search.Editable = !busy;
        ResetButton.Disabled = busy; RefillButton.Disabled = busy; LabButton.Disabled = busy;
    }

    private async Task<ActionExecutionResult> CastSelected()
    {
        if (_leaving || _casting || SelectedSpell is not { } spell) return ActionExecutionResult.Rejected;
        int variant = spell.Spell.HasCostVariants ? VariantChoice.GetSelectedId() : -1;
        SetCasting(true);
        try
        {
            string hero = HeroFor(spell);
            Start(hero);
            for (int frame = 0; frame < 300 && !_combat!.IsPlayerTurn; frame++)
            {
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                if (_leaving) return ActionExecutionResult.Rejected;
            }
            if (!_combat!.IsPlayerTurn) throw new InvalidOperationException("Caster turn did not start.");
            BeginCaptureCamera();
            var session = _combat.Session!;
            string fixture = PrepareFixture(spell.SpellId);
            _autoResolvedTargets = 0; _autoPlayed = 0;
            session.Runtime!.Events.SpellResolved += resolved => _autoResolvedTargets = resolved.Context?.TargetResults?.Count ?? 0;
            _combat.GetNode<Node3D>("%PopupLayer").ChildEnteredTree += node =>
            {
                if (node is StockSpellFx) _autoPlayed++;
            };
            session.ReactionPromptHandler = view => { view.Choice.Index = 0; return Task.FromResult(true); };
            session.PlayerActions.ForcedMovementDestinationChooser = (actor, target, tiles) =>
                Task.FromResult<PF2e.Vector2Int?>(tiles.Count > 0 ? tiles[0] : null);
            if (HitButton.ButtonPressed)
            {
                using var entered = session.Runtime!.Enter();
                int roll = spell.Spell.DefenseType == PF2e.Data.SpellDefenseType.SpellAttack ? 20 : 1;
                for (int i = 0; i < 32; i++) session.Runtime.Random.EnqueueD20(roll);
            }
            Status.Text = $"Casting {spell.ActionName}";
            var result = await CastAtAutoTargets(spell, variant);
            if (_leaving) return result;
            _autoCastCount++;
            if (fixture.Length > 0) AutoAim.Text += "  /  " + fixture;
            Status.Text = $"{spell.ActionName}: {result}" + (_autoPlayed == 0 && result == ActionExecutionResult.Completed
                ? " / No spell VFX emitted" : "");
            if (result != ActionExecutionResult.Completed) RepeatButton.ButtonPressed = false;
            return result;
        }
        catch (Exception error)
        {
            if (!_leaving)
            {
                Status.Text = error.Message;
                RepeatButton.ButtonPressed = false;
                GD.PushError(error.ToString());
            }
            return ActionExecutionResult.Rejected;
        }
        finally
        {
            if (!_leaving && _combat?.Session?.Runtime is { } runtime)
            {
                using var entered = runtime.Enter();
                runtime.Random.ClearAllOverrides();
            }
            _repeatRemaining = RepeatDelay;
            if (!_leaving) SetCasting(false);
        }
    }
}
