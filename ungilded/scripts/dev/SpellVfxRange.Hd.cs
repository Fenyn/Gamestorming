using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Fx;
using Ungilded.Presets;

namespace Ungilded.Dev;

/// <summary>Whole casts through the live combat, from the gathering light to a clear board.
/// Args: --hd-vfx-test --spell=id, optional --before for a build without the new effects.</summary>
public partial class SpellVfxRange
{
    // An ability rolls its dice before its effect plays, and two Strikes roll twice.
    private static int HdFrames => CaptureFilter(OS.GetCmdlineUserArgs()) is not { } id || SpellVfxCatalog.AbilityLook(id) == null ? 200
        : id is "double-slice" or "flurry-of-blows" ? 800 : 340;
    private string? _aiSpell;
    private Vector3 _shakeRest;
    private ShakePivot? _shakeSource;
    private static bool Hd => OS.GetCmdlineUserArgs().Contains("--hd-vfx-test");

    /// <summary>Room between the caster, one ally and the targets, so each part of a cast can be seen.</summary>
    private static void SpreadForHd(CombatSetup setup)
    {
        PF2e.Vector2Int[] heroes = { new(3, 5), new(2, 6), new(2, 2), new(4, 9), new(0, 4) };
        if (OS.GetCmdlineUserArgs().Contains("--touch") || CaptureFilter(OS.GetCmdlineUserArgs()) is { } id && SpellVfxCatalog.AbilityLook(id)?.Moment is AbilityVfxMoment.Hit or AbilityVfxMoment.Hit2 or AbilityVfxMoment.Reach) (heroes[0], heroes[1]) = (new(7, 5), new(6, 6));
        PF2e.Vector2Int[] foes = { new(8, 5), new(9, 3) };
        for (int index = 0; index < setup.Party.Count; index++) setup.Party[index] = (setup.Party[index].Item1, heroes[index]);
        for (int index = 0; index < setup.Enemies.Count; index++) setup.Enemies[index] = (setup.Enemies[index].Item1, foes[index]);
    }

    private static (string Id, string Hero, int Variant, bool Ally, bool Ability)[] HdCases => new[]
    {
        ("fireball", "fenwick", -1, false, false), ("frostbite", "fenwick", -1, false, false),
        ("heal", "tharr", 1, true, false), ("harm", "tharr", 1, false, false), ("stabilize", "tharr", -1, true, false), ("force-barrage", "fenwick", 2, false, false),
        ("elemental-toss", "flick", -1, false, false), ("haste", "fenwick", -1, true, false),
        ("lay-on-hands", "aldric", -1, true, true), ("rage", "arkus", -1, false, true),
        ("vicious-swing", "arkus", -1, false, true), ("double-slice", "aldric", -1, false, true), ("flurry-of-blows", "josen", -1, false, true),
        ("twin-parry", "aldric", -1, false, true), ("demoralize", "arkus", -1, false, true), ("hunt-prey", "thistle", -1, false, true),
        ("dragons-rage-breath", "arkus", -1, false, true), ("courageous-anthem", "wynn", -1, false, true),
        // The default looks: helpful, harmful, damaging, place.
        ("invisibility", "fenwick", -1, true, false), ("paranoia", "flick", -1, false, false),
        ("spiritual-armament", "tharr", -1, false, false), ("mist", "grub", -1, false, false),
        // The spells made from parts.
        ("paralyze", "fenwick", -1, false, false), ("grasping-vine", "fenwick", -1, false, false),
        ("cave-fangs", "fenwick", -1, false, false), ("resist-energy", "fenwick", -1, true, false),
        ("vampiric-feast", "fenwick", -1, false, false), ("summon-undead", "fenwick", -1, false, false),
        ("unexpected-windfall", "fenwick", -1, false, false),
    };

    /// <summary>A spell without a case of its own is cast by the first hero, at an ally when it harms nobody.</summary>
    private static (string Id, string Hero, int Variant, bool Ally, bool Ability) HdCase(string id)
        => HdCases.FirstOrDefault(test => test.Id == id) is { Id: not null } known ? known
            : SpellVfxCatalog.AbilityLook(id) is { } look ? (id, OS.GetCmdlineUserArgs().FirstOrDefault(arg => arg.StartsWith("--hero="))?[7..] ?? "arkus", -1, false, true)
            : (id, "fenwick", -1, RangeSpell(id).Spell is { DefenseType: PF2e.Data.SpellDefenseType.None, IsDamaging: false }, false);

    private static int SquaresVariant(string id)
        => RangeSpell(id).Spell.CostVariants?.FindIndex(variant => variant.Area?.Type == PF2e.Data.AreaType.Squares) ?? -1;

    /// <summary>An ability case needs a hero who has the ability.</summary>
    private static PF2eCharacter? AbilityHero(string id)
    {
        string? tested = CaptureFilter(OS.GetCmdlineUserArgs());
        if (id == "arkus")
        {
            var arkus = tested == "dragons-rage-breath"
                ? PresetCharacters.BuildFreeplay(new() { HeroId = "arkus", Instinct = "dragon", Picks = [new(6, Ungilded.Freeplay.FreeplayOptions.Class,
                    Ungilded.Freeplay.FreeplayOptions.All.First(option => option.Id.StartsWith("dragons-rage-breath")).Id)] }, 6)
                : PresetCharacters.BuildFreeplay(new() { HeroId = "arkus" }, 3);
            GrantTested(arkus, tested);
            return arkus;
        }
        if (id is not ("aldric" or "josen" or "thistle" or "wynn") && OS.GetCmdlineUserArgs().All(arg => arg != "--hero=" + id) || BulwarkWayfarers.Find(id) == null) return null;
        var hero = PresetCharacters.BuildWayfarer(BulwarkWayfarers.Find(id)!, 1);
        if (tested is "double-slice" or "twin-parry")
        {
            hero.Equipment.StowShield(hero);
            hero.Equipment.DrawOffHand(new PF2e.Equipment.WeaponDefinition { ItemName = "Shortsword", DamageDice = new PF2e.Data.DiceFormula(1, 6, 0) });
            if (tested == "twin-parry") hero.Features.GrantFeature(Ungilded.Freeplay.FreeplayOptions.All.First(option => option.Id.StartsWith("twin-parry")).Factory());
            else hero.Features.GrantFeature(Ungilded.Freeplay.FreeplayOptions.Find("double-slice-fighter").Factory());
        }
        else if (tested != null && HdCases.All(test => test.Id != tested)) GrantTested(hero, tested);
        return hero;
    }

    private static void GrantTested(PF2eCharacter hero, string? tested)
    {
        if (tested != null && Ungilded.Freeplay.FreeplayOptions.All.FirstOrDefault(option => option.Id.StartsWith(tested)) is { } feat)
            hero.Features.GrantFeature(feat.Factory());
    }

    private async Task RunHdChecks()
    {
        try
        {
            string? only = CaptureFilter(OS.GetCmdlineUserArgs());
            if (Option("reel") is { } reel) await RunReel(reel);
            else if (Option("light") is { } light) await RunLight(only!, light);
            else if (Option("aura") is { } aura) await RunAura(only!, aura);
            else if (Option("monster") is { } monster) await RunMonster(monster, only!);
            else foreach (var test in only == null ? HdCases : only.Split(',').Select(HdCase)) await RunHd(test);
            _combat!.EndHostedEncounter();
        }
        catch (Exception error) { GD.PushError(error.ToString()); _failures++; }
        GD.Print($"HD VFX RESULT: {(_failures == 0 ? "PASS" : "FAIL")} ({_failures} failures)");
        GetTree().Quit(_failures == 0 ? 0 : 1);
    }

    private async Task RunHd((string Id, string Hero, int Variant, bool Ally, bool Ability) test)
    {
        _aiSpell = OS.GetCmdlineUserArgs().Contains("--ai") ? test.Id : null;
        Start(test.Hero);
        for (int frame = 0; frame < 300 && !_combat!.IsPlayerTurn; frame++)
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree().CreateTimer(0.8), SceneTreeTimer.SignalName.Timeout);
        var session = _combat!.Session!;
        session.ReactionPromptHandler = view => { view.Choice.Index = 0; return Task.FromResult(Option("element") == null); };
        // Stands in for the player's square pick: open floor between the two sides, after a look at the board.
        session.PlayerActions.ForcedMovementDestinationChooser = async (_, _, tiles) =>
        {
            await ToSignal(GetTree().CreateTimer(test.Id == "grasping-vine" ? 1.6 : 0.05), SceneTreeTimer.SignalName.Timeout);
            return tiles.OrderBy(tile => Math.Abs(tile.x - 6) + Math.Abs(tile.y - 5)).First();
        };
        if (!test.Ability) session.Run(() => { PrepareFixture(test.Id); return Task.CompletedTask; }).Wait();
        var party = session.Team1.ToArray();
        var caster = party.First(c => c.Id == test.Hero || c.Id.Contains(test.Hero) || c.Name.ToLowerInvariant().Contains(test.Hero));
        var target = test.Ally ? party.First(c => c != caster && Math.Abs(c.GridPosition.x - caster.GridPosition.x) <= 1 && Math.Abs(c.GridPosition.y - caster.GridPosition.y) <= 1) : session.Team2.First();
        int stock = 0, bolts = 0, casting = 0, generic = 0;
        var families = new System.Collections.Generic.List<string>();
        var popup = _combat.GetNode<Node3D>("%PopupLayer");
        void Watch(Node node)
        {
            if (node is SpellVeil && OS.GetCmdlineUserArgs().Contains("--no-veil")) ((Node3D)node).Hide();
            if (OS.GetCmdlineUserArgs().Contains("--no-light")) foreach (var lamp in node.FindChildren("*", "Light3D", true, false)) ((Node3D)lamp).Hide();
            if (node is SpellBoltFx) bolts++;
            else if (node is StockSpellFx fx)
            {
                families.Add(fx.Family);
                if (fx.Family != test.Id && (fx.Family.StartsWith("cast-") || fx.Family.StartsWith("hand-"))) casting++; else if (!fx.Family.StartsWith("ping-")) stock++;
            }
            else if (node is HitSpark or TreatWounds) generic++;
        }
        popup.ChildEnteredTree += Watch;
        using (session.Runtime!.Enter())
            for (int roll = 0; roll < 16; roll++)
                session.Runtime.Random.EnqueueD20(test.Id == "elemental-toss" || test.Ability ? 15 : 5);
        BeginCaptureCamera();
        GetNode<CanvasLayer>("Controls").Hide();
        _combat.GetNode<CanvasLayer>("%HUD").Hide();
        var centre = new Vector3(6, 0.7f, 5.5f);
        RangeCamera.GlobalPosition = centre + (CaptureEye - CaptureLookAt);
        RangeCamera.LookAt(centre);
        if (test.Id == "dragons-rage-breath") PF2e.Utilities.RageRules.Begin(caster);
        RangeCamera.Fov = test.Id is "dragons-rage-breath" or "fireball" or "mist" or "cave-fangs" ? 40 : 28;
        _shakeRest = RangeCamera.GlobalPosition;
        _shakeSource = _combat.FindChildren("*", nameof(ShakePivot), true, false).OfType<ShakePivot>().FirstOrDefault();
        var actions = session.PlayerActions;
        bool ai = OS.GetCmdlineUserArgs().Contains("--ai");
        if (ai) _combat.Call("SetAutobattle", caster.UniqueId, true);
        var run = ai ? Task.FromResult(ActionExecutionResult.Completed) : test.Id switch
        {
            _ when test.Ability => PlayerActionExecutor.IsSelfSkill(test.Id) ? actions.ExecuteSelfSkill(caster, test.Id)
                : actions.ExecuteSkillAction(caster, test.Id, target.GridPosition),
            _ when PF2e.Utilities.ContiguousSquares.AreaOf(RangeSpell(test.Id), null) != null => actions.ExecuteCastSquares(caster, RangeSpell(test.Id).SpellId, SquaresVariant(test.Id),
                new[] { target.GridPosition, target.GridPosition + PF2e.Vector2Int.up, target.GridPosition - PF2e.Vector2Int.right, target.GridPosition - PF2e.Vector2Int.right + PF2e.Vector2Int.up }),
            _ => actions.ExecuteCast(caster, RangeSpell(test.Id).SpellId, test.Variant, target.GridPosition),
        };
        await CaptureHd(ai ? "ai-" + test.Id : test.Id);
        var result = await run;
        popup.ChildEnteredTree -= Watch;
        GD.Print($"  {test.Id}: {string.Join(", ", families)}; {bolts} bolt scenes, {generic} generic");
        Check(test.Id + " resolves through the player command", result == ActionExecutionResult.Completed);
        if (!OS.GetCmdlineUserArgs().Contains("--before"))
        {
            Check(test.Id + " plays its effect once per recipient", stock >= 1);
            Check(test.Id + " plays no generic effect over it", ai || generic == 0);
            // The engine may prefer another known spell. The fire burst is the one these heroes choose.
            var profile = test.Ability ? SpellVfxCatalog.Find(test.Id) : SpellVfxCatalog.For(RangeSpell(ai && families.Contains("fireball") ? "fireball" : test.Id), caster);
            if (!test.Ability) Check(test.Id + " gathers light at the caster first", ai ? casting >= 2 : casting == 2);
            if (profile?.Bolt != null) Check(test.Id + " flies one bolt scene", ai ? bolts >= 1 : bolts == 1);
        }
        await ToSignal(GetTree().CreateTimer(2.0), SceneTreeTimer.SignalName.Timeout);
        Check(test.Id + " leaves nothing behind", !popup.GetChildren().Any(node => node is StockSpellFx or SpellBoltFx or SpellVeil));
        using (session.Runtime!.Enter()) session.Runtime.Random.ClearAllOverrides();
        ReleaseCaptureCamera();
    }

    private async Task CaptureHd(string id)
    {
        if (DisplayServer.GetName().Equals("headless")) { await ToSignal(GetTree().CreateTimer(HdFrames / 60.0), SceneTreeTimer.SignalName.Timeout); return; }
        var folder = ProjectSettings.GlobalizePath("res://.godot/hd_live").PathJoin(Option("element") is { } element ? id + "-" + element : id);
        DirAccess.MakeDirRecursiveAbsolute(folder);
        for (int tick = 0; tick < HdFrames; tick++)
        {
            await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
            // The capture camera takes the shake the fight camera would show.
            if (_shakeSource != null) RangeCamera.GlobalPosition = _shakeRest + _shakeSource.Position;
            if (tick % 2 != 0) continue;
            var frame = GetViewport().GetTexture().GetImage();
            frame.Convert(Image.Format.Rgba8);
            if (ProjectSettings.GetSetting("rendering/viewport/hdr_2d", false).AsBool()) frame.LinearToSrgb();
            frame.Convert(Image.Format.Rgb8);
            frame.SaveJpg(folder.PathJoin($"{tick:000}.jpg"), 0.94f);
        }
    }
}
