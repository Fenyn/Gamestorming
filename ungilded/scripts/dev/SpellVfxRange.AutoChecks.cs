using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using Ungilded.Fx;

namespace Ungilded.Dev;

public partial class SpellVfxRange
{
    private int _autoResolvedTargets;
    private int _autoPlayed;
    private int _autoCastCount;

    private async Task RunAutoTargetChecks()
    {
        var tree = GetTree();
        try
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            Search.Text = "no-such-spell";
            Search.EmitSignal(LineEdit.SignalName.TextChanged, Search.Text);
            Check("Empty search disables cast", CastButton.Disabled && _filteredSpells.Count == 0);
            Search.Text = "";
            Search.EmitSignal(LineEdit.SignalName.TextChanged, Search.Text);
            Check("Picker deduplicates host aliases", _rangeSpells.Select(s => s.SpellId).Distinct().Count() == _rangeSpells.Count);
            var cases = new[] { ("electric-arc", -1), ("void-warp", -1), ("ignition", 0), ("ignition", 1),
                ("shield", -1), ("guidance", -1), ("preset-heal", 0), ("preset-heal", 1), ("preset-heal", 2),
                ("freeplay-harm", 1), ("soothe", -1), ("spirit-link", -1), ("forbidding-ward", -1),
                ("grease", 0), ("breathe-fire", -1), ("lightning-bolt", -1), ("fireball", -1),
                ("force-barrage", 2), ("blazing-bolt", 2), ("splinter-volley", 1), ("runic-weapon", -1),
                ("command", -1), ("force-bolt", -1), ("spout", 1), ("stabilize", -1),
                ("vitality-lash", -1), ("hippocampus-retreat", -1), ("slashing-gust", -1) };
            bool allSpells = OS.GetCmdlineUserArgs().Contains("--all-spells");
            if (allSpells)
                cases = _rangeSpells.SelectMany(s => s.Spell.HasCostVariants
                    ? Enumerable.Range(0, s.Spell.CostVariants.Count).Select(v => (s.SpellId, v))
                    : new[] { (s.SpellId, -1) }).ToArray();
            foreach (var (id, variant) in cases)
            {
                int index = _filteredSpells.FindIndex(s => s.SpellId == id);
                Check(id + " is available in the picker", index >= 0);
                if (index < 0) continue;
                SpellChoice.Select(index); SelectSpell();
                if (variant >= 0) VariantChoice.Select(variant);
                var result = await CastSelected();
                Check($"{id} variant {variant} casts with auto-targets", result == ActionExecutionResult.Completed);
                Check(id + " consumes actions", _casters[0].Actions.TotalActionsRemaining < 3);
                if (!allSpells) Check(id + " plays spell VFX", _autoPlayed > 0);
                else if (_autoPlayed == 0) GD.Print($"  VFX GAP: {id} variant {variant} emitted no stock spell effect");
                if (id is "electric-arc" or "lightning-bolt" || id == "blazing-bolt" && variant == 2
                    || id == "splinter-volley" && variant == 1)
                    Check(id + " resolves on both enemies", _autoResolvedTargets >= 2 && _autoPlayed >= 2);
                if (id == "electric-arc" && DisplayServer.GetName() != "headless")
                {
                    await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
                    DirAccess.MakeDirRecursiveAbsolute(ProjectSettings.GlobalizePath(ShotPath));
                    GetViewport().GetTexture().GetImage().SavePng(ShotPath.PathJoin("auto-target-range.png"));
                }
                Check(id + " releases control lock", !_casting && !CastButton.Disabled);
            }
            int electric = _filteredSpells.FindIndex(s => s.SpellId == "electric-arc");
            SpellChoice.Select(electric); SelectSpell();
            HitButton.ButtonPressed = false;
            Check("Normal-roll mode completes a cast", await CastSelected() == ActionExecutionResult.Completed);
            HitButton.ButtonPressed = true;
            int count = _autoCastCount;
            RepeatButton.ButtonPressed = true;
            for (int frame = 0; frame < 1800 && _autoCastCount < count + 2; frame++)
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            RepeatButton.ButtonPressed = false;
            Check("Repeat casts twice without overlap", _autoCastCount >= count + 2);
            for (int frame = 0; frame < 600 && _casting; frame++)
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            Check("Repeat stops and unlocks controls", !_casting);
            var leavingCast = CastSelected();
            await ToSignal(tree.CreateTimer(0.15), SceneTreeTimer.SignalName.Timeout);
            tree.ChangeSceneToFile(LabScenePath);
            await ToSignal(tree, SceneTree.SignalName.ProcessFrame);
            await leavingCast;
            Check("Leaving during a cast releases the range", _leaving && tree.CurrentScene != this);
        }
        catch (Exception error) { GD.PushError(error.ToString()); _failures++; }
        GD.Print($"AUTO TARGET RESULT: {(_failures == 0 ? "PASS" : "FAIL")} ({_failures} failures)");
        tree.Quit(_failures == 0 ? 0 : 1);
    }
}
