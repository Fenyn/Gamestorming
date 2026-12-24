using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Data;
using Ungilded.Fx;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>A monster uses its own breath or roar on the party on its own turn.
/// Args: --hd-vfx-test --monster=slug --spell=ability, optional --gap=squares, --bestiary for the older pack, --blind heroes,
/// --grab for a hero next to it already in its hold (--grab=0 for the first hero), --awake for heroes who can act, --probe for the ability's event alone (hit-slashing or hit-fire-critical is an ordinary hit, --back for one on the monster), --prone heroes, --ally=slug for a second monster beside it, --friend=slug for a creature in place of the second hero, --hurt for a monster at half its Hit Points, --hp=number for one with that many left, --fell for a monster at 1 Hit Point against heroes who can act, --held for one that can't move, --spellless for one without spells, --low for level 1 heroes, --rolled for rolled initiative.</summary>
public partial class SpellVfxRange
{
    private const int FramesBefore = 12, FramesAfter = 120, FramesOfOneBlow = 10;

    private static string? Option(string name)
        => OS.GetCmdlineUserArgs().FirstOrDefault(arg => arg.StartsWith($"--{name}=", StringComparison.Ordinal))?[(name.Length + 3)..];

    private static bool Flag(string name) => OS.GetCmdlineUserArgs().Contains("--" + name);

    private static void PlaceMonster(CombatSetup setup, DataManager data, string slug)
    {
        var definition = data.ResolveCreature(new CreatureRef { DisplayName = slug.Replace('-', ' ').Capitalize(), Slug = slug,
            Pack = OS.GetCmdlineUserArgs().Contains("--bestiary") ? "pathfinder-bestiary" : "pathfinder-monster-core" })!;
        int gap = int.Parse(Option("gap") ?? "2");
        setup.Enemies.Clear();
        var first = CreatureFactory.Create(definition, teamId: 2);
        PF2eVec[] squares = { new(5, 5), new(5, 4), new(4, 6), new(4, 3) };
        for (int index = 0; index < setup.Party.Count; index++)
        {
            var hero = setup.Party[index].Item1;
            if (index == 1 && Option("friend") is { } mate) hero = CreatureFactory.Create(data.ResolveCreature(new CreatureRef { DisplayName = mate.Replace('-', ' ').Capitalize(), Slug = mate, Pack = "pathfinder-monster-core" })!, teamId: 1);
            setup.Party[index] = (hero, squares[index]);
            if (!Flag("fell") && !Flag("awake")) hero.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Stunned), 999);
            if (Flag("blind")) hero.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Blinded));
        }
        setup.Enemies.Add((first, new PF2eVec(6 + gap, 4)));
        // This one needs a partner on the far side of the party.
        if (slug == "string-slime") setup.Enemies.Add((CreatureFactory.Create(definition, teamId: 2), new PF2eVec(1, 4)));
        if (Option("ally") is { } friend) setup.Enemies.Add((CreatureFactory.Create(data.ResolveCreature(new CreatureRef { DisplayName = friend.Replace('-', ' ').Capitalize(), Slug = friend,
            Pack = "pathfinder-monster-core" })!, teamId: 2), new PF2eVec(6 + gap, 5)));
        if (Flag("prone")) foreach (var (hero, _) in setup.Party) hero.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Prone));
        if (Flag("grab") || Option("grab") != null) setup.Party[int.Parse(Option("grab") ?? "1")].Item1.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Grabbed), 99, source: first, conditionSource: PF2e.Utilities.GrappleHold.Of(first));
        foreach (var (monster, _) in setup.Enemies)
        {
            if (Option("hp") is { } left) monster.Health.SetCurrentHP(int.Parse(left)); else if (Flag("hurt")) monster.Health.SetCurrentHP(monster.Health.MaxHP / 2);
            if (Flag("fell")) monster.Health.SetCurrentHP(1); else if (!Flag("hurt") && Option("hp") == null) monster.Health.GrantTempHP(1000);
            if (Flag("spellless")) { monster.Spellcasting?.Cantrips.Clear(); monster.Spellcasting?.LeveledSpells.Clear(); }
            if (Flag("held")) monster.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Immobilized));
        }
    }

    /// <summary>The event the rules send when an ability starts, without its rules.</summary>
    private async Task ShowAbility(ICharacter by, ICharacter on, string ability)
    {
        await ToSignal(GetTree().CreateTimer(1.0), SceneTreeTimer.SignalName.Timeout);
        if (ability.StartsWith("hit-", StringComparison.Ordinal))
        {
            var words = ability.Split('-');
            if (Flag("back")) (by, on) = (on, by);
            await _combat!.PresentProbe(new BattleEvent { Type = BattleEventType.DamageDealt, Source = by, Target = on, IntValue = 9, DamageType = Enum.Parse<DamageType>(words[1], ignoreCase: true),
                Degree = words.Length > 2 ? DegreeOfSuccess.CriticalSuccess : DegreeOfSuccess.Success });
            return;
        }
        var evt = new BattleEvent { Type = BattleEventType.AbilityStarted, Source = by, Target = on, Description = ability };
        evt.Set(AbilityEventKeys.Id, ability);
        evt.Set(AbilityEventKeys.Targets, new List<ICharacter> { on });
        var moment = SpellVfxCatalog.AbilityLook(ability, by)?.Moment;
        if (moment == AbilityVfxMoment.Tile) evt.Set(AbilityEventKeys.Aim, new PF2eVec(by.GridPosition.x - 1, by.GridPosition.y));
        await _combat!.PresentProbe(evt);
        if (moment != AbilityVfxMoment.Trail) return;
        for (int step = 0; step < 4; step++)
        {
            var from = new PF2eVec(by.GridPosition.x, by.GridPosition.y + step);
            var stride = new BattleEvent { Type = BattleEventType.MovementStep, Source = by, Path = new List<PF2eVec> { from, new(from.x, from.y + 1) } };
            stride.Set(AbilityEventKeys.Id, ability);
            await _combat!.PresentProbe(stride);
        }
    }

    private async Task RunMonster(string slug, string ability)
    {
        if (Option("as") is { } strike) SpellVfxCatalog.LendLook(slug, strike, ability);
        Start("fenwick");
        var session = _combat!.Session!;
        foreach (var hero in session.Team1) { session.SetAutoReactions(hero, true); session.SetAiToggle(hero, true); }
        BeginCaptureCamera();
        GetNode<CanvasLayer>("Controls").Hide();
        _combat.GetNode<CanvasLayer>("%HUD").Hide();
        var centre = new Vector3(6.5f, 0.7f, 5.2f);
        RangeCamera.GlobalPosition = centre + (CaptureEye - CaptureLookAt);
        RangeCamera.LookAt(centre);
        RangeCamera.Fov = 40;
        _shakeRest = RangeCamera.GlobalPosition;
        _shakeSource = _combat.FindChildren("*", nameof(ShakePivot), true, false).OfType<ShakePivot>().FirstOrDefault();
        var popup = _combat.GetNode<Node3D>("%PopupLayer");
        var look = SpellVfxCatalog.AbilityLook(ability, session.Team2[0]);
        string family = look?.Family["hd-".Length..] ?? "feat-" + ability;
        int areas = 0, answers = 0, sparks = 0, bolts = 0;
        var struckAt = Vector3.Zero;
        ulong struckOn = 0;
        // After the look of one blow the fight goes on, and the next Strike has a spark of its own.
        bool OfThisBlow(HitSpark spark) => look?.Moment is not (AbilityVfxMoment.Hit or AbilityVfxMoment.Hit2)
            || Engine.GetProcessFrames() - struckOn <= FramesOfOneBlow && ((spark.Position - struckAt) * new Vector3(1, 0, 1)).Length() < 0.6f;
        void Watch(Node node)
        {
            if (node is StockSpellFx fx) { if (fx.Family == family || fx.Family.StartsWith(family + "-", StringComparison.Ordinal) && fx.Family != family + "-2") { areas++; struckAt = fx.Position; struckOn = Engine.GetProcessFrames(); } else if (fx.Family == family + "-2") answers++; }
            else if (node is SpellBoltFx && look?.Moment == AbilityVfxMoment.Burst && areas == 0 && bolts == 0) bolts++;
            else if (node is HitSpark spark && areas > 0 && OfThisBlow(spark)) sparks++;
        }
        popup.ChildEnteredTree += Watch;
        bool headless = DisplayServer.GetName().Equals("headless");
        var kept = new List<Image>();
        int after = 0;
        if (Flag("probe")) _ = ShowAbility(session.Team2[0], session.Team1[1], ability);
        int until = int.Parse(Option("after") ?? FramesAfter.ToString()), every = int.Parse(Option("every") ?? "2");
        for (int tick = 0; tick < int.Parse(Option("ticks") ?? "4200") && after < until; tick++)
        {
            if (areas + (Flag("fell") ? 0 : bolts) > 0) after++;
            if (headless) { await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame); continue; }
            // The turn crystal would hide the head of the one behind it.
            foreach (var unit in session.Team1.Concat(session.Team2)) _combat.UnitVisual(unit)?.HoldTurnMarker(true);
            await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
            if (_shakeSource != null) RangeCamera.GlobalPosition = _shakeRest + _shakeSource.Position;
            if (tick % every != 0) continue;
            var frame = GetViewport().GetTexture().GetImage();
            frame.Convert(Image.Format.Rgba8);
            if (ProjectSettings.GetSetting("rendering/viewport/hdr_2d", false).AsBool()) frame.LinearToSrgb();
            frame.Convert(Image.Format.Rgb8);
            kept.Add(frame);
            if (after == 0 && kept.Count > int.Parse(Option("before") ?? FramesBefore.ToString())) kept.RemoveAt(0);
        }
        popup.ChildEnteredTree -= Watch;
        if (!headless)
        {
            var folder = ProjectSettings.GlobalizePath("res://.godot/hd_live").PathJoin(family["feat-".Length..]);
            DirAccess.MakeDirRecursiveAbsolute(folder);
            for (int index = 0; index < kept.Count; index++) kept[index].SaveJpg(folder.PathJoin($"{index:000}.jpg"), 0.94f);
        }
        GD.Print($"  {ability}: {areas} area, {answers} answers, {bolts} bolts, {sparks} plain sparks");
        Check(ability + " plays its effect", look?.Moment == AbilityVfxMoment.Trail ? areas > 1 : look?.Moment is AbilityVfxMoment.Hit ? areas > 0 : areas == 1);
        Check(ability + " plays no plain hit spark over it", sparks == 0);
        if (look?.Second != null) Check(ability + " shows on those who hear it", answers > 0);
        ReleaseCaptureCamera();
    }
}
