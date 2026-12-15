using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Autoload;
using Ungilded.Combat;
using Godot;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.Dev;

/// <summary>
/// Measures the turn order strip's refresh cost and checks that its rows keep their order. It
/// drives the harness fight to a hero turn, then counts refresh calls and allocated bytes while the
/// board idles and while shown HP and conditions change. Timing and byte counts are printed as
/// evidence; only the row checks gate the result.
/// </summary>
public partial class TurnRowsSpike : SpikeBase
{
    [Export] public PackedScene? CombatScene { get; set; }
    [Export] public int StartLevel { get; set; } = 2;
    [Export] public int CombatSeed { get; set; } = 1337;

    /// <summary>Process frames the idle and active runs last.</summary>
    [Export] public int MeasuredFrames { get; set; } = 120;

    /// <summary>Direct refresh calls in each isolated measurement.</summary>
    [Export] public int IsolatedCalls { get; set; } = 1000;

    /// <summary>Process frames between condition changes in the active run.</summary>
    [Export] public int ConditionEveryFrames { get; set; } = 10;

    /// <summary>Direct refresh calls between HP changes in the isolated active run.</summary>
    [Export] public int HpChangeEveryCalls { get; set; } = 10;

    /// <summary>Seconds to wait for a hero turn or for the hero's delay to start.</summary>
    [Export] public float TurnWaitSeconds { get; set; } = 60f;

    [Export] public float PollSeconds { get; set; } = 0.1f;

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);
        if (CombatScene == null) { AbortFail("[TurnRows] CombatScene not assigned."); return; }
        var setup = HarnessEncounter.Build(data, StartLevel, generatedMap: false, HarnessEncounter.SewerBiome, 0, CombatSeed);
        Check("the harness encounter builds", setup != null);
        if (setup == null) return;

        var scene = CombatScene.Instantiate<CombatScene>();
        AddChild(scene);
        scene.StartEncounter(setup);
        var session = scene.Session;
        Check("the encounter started a session", session != null);
        if (session == null) return;
        foreach (var hero in session.Team1) session.SetAutoReactions(hero, true);
        await WaitFor(() => scene.IsPlayerTurn);
        Check("a hero turn arrived", scene.IsPlayerTurn);
        if (!scene.IsPlayerTurn) return;
        Check("the strip lists all four combatants", scene.TimelineRows.Count == 4);

        await MeasureIdle(scene);
        await MeasureActive(scene);
        await CheckApplyingCondition(scene);
        CheckShownHp(scene);
        CheckDeathRemoval(scene);
        await CheckDelayedTurn(scene);
        scene.EndHostedEncounter();
    }

    private async Task MeasureIdle(CombatScene scene)
    {
        int refreshes = scene.TurnRowRefreshCount, renders = scene.TurnRowRenderCount;
        long bytes = GC.GetAllocatedBytesForCurrentThread();
        await WaitFrames(MeasuredFrames);
        bytes = GC.GetAllocatedBytesForCurrentThread() - bytes;
        Print("idle frames", MeasuredFrames, scene.TurnRowRefreshCount - refreshes, scene.TurnRowRenderCount - renders, bytes);
        Check("idle frames render the strip zero times", scene.TurnRowRenderCount == renders);

        scene.RefreshTurnRows();
        refreshes = scene.TurnRowRefreshCount; renders = scene.TurnRowRenderCount;
        bytes = GC.GetAllocatedBytesForCurrentThread();
        for (int i = 0; i < IsolatedCalls; i++) scene.RefreshTurnRows();
        bytes = GC.GetAllocatedBytesForCurrentThread() - bytes;
        Print("idle isolated calls", IsolatedCalls, scene.TurnRowRefreshCount - refreshes, scene.TurnRowRenderCount - renders, bytes);
    }

    private async Task MeasureActive(CombatScene scene)
    {
        using var entered = scene.Session!.Runtime!.Enter();
        var hero = scene.Session!.Team1[0];
        var visual = scene.RowUnit(hero.UniqueId)!;
        int max = hero.Health.MaxHP;
        hero.Conditions.AddCondition(ConditionDatabase.Instance.Prone);
        var instance = hero.Conditions.GetAllConditions().First();

        int refreshes = scene.TurnRowRefreshCount, renders = scene.TurnRowRenderCount;
        long bytes = GC.GetAllocatedBytesForCurrentThread();
        for (int frame = 0; frame < MeasuredFrames; frame++)
        {
            visual.UpdateHealthBar(hp: max - frame % 5);
            if (frame % ConditionEveryFrames == 0)
                scene.AfterPresented(ConditionEvent(hero, instance, frame / ConditionEveryFrames % 2 == 0));
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        bytes = GC.GetAllocatedBytesForCurrentThread() - bytes;
        Print("active frames", MeasuredFrames, scene.TurnRowRefreshCount - refreshes, scene.TurnRowRenderCount - renders, bytes);

        refreshes = scene.TurnRowRefreshCount; renders = scene.TurnRowRenderCount;
        bytes = GC.GetAllocatedBytesForCurrentThread();
        for (int i = 0; i < IsolatedCalls; i++)
        {
            if (i % HpChangeEveryCalls == 0) visual.UpdateHealthBar(hp: max - i / HpChangeEveryCalls % 5);
            scene.RefreshTurnRows();
        }
        bytes = GC.GetAllocatedBytesForCurrentThread() - bytes;
        Print("active isolated calls", IsolatedCalls, scene.TurnRowRefreshCount - refreshes, scene.TurnRowRenderCount - renders, bytes);

        hero.Conditions.RemoveConditionInstance(instance.InstanceId);
        scene.AfterPresented(ConditionEvent(hero, instance, applied: false));
        visual.UpdateHealthBar();
        scene.RefreshTurnRows();
    }

    private static BattleEvent ConditionEvent(ICharacter target, ConditionInstance instance, bool applied)
    {
        var evt = new BattleEvent
        {
            Type = applied ? BattleEventType.ConditionApplied : BattleEventType.ConditionRemoved,
            Target = target,
        };
        evt.Set(ConditionEventKeys.Instance, instance);
        evt.Set(ConditionEventKeys.Key, ConditionTracker.DistinctKey(instance));
        return evt;
    }

    /// <summary>Two frightened applications from the engine's own events: the row shows the one that
    /// applies, the lower value once the higher one ends, and nothing once the last one ends.</summary>
    private async Task CheckApplyingCondition(CombatScene scene)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        var foes = session.Team2.Where(foe => foe.Health.IsAlive).ToList();
        Check("two foes to frighten the hero", foes.Count >= 2);
        if (foes.Count < 2) return;
        var frightened = ConditionDatabase.Instance.Frightened;
        string Mark() => scene.TimelineRows.First(r => r.Id == hero.UniqueId).Conditions
            .FirstOrDefault(m => m.IconKey == nameof(Condition.Frightened))?.Label ?? "none";

        ConditionInstance high, low;
        using (session.Runtime!.Enter())
        {
            high = hero.Conditions.AddCondition(frightened, 2, source: foes[0]);
            low = hero.Conditions.AddCondition(frightened, 1, source: foes[1]);
        }
        Check("the two applications stay apart", !ReferenceEquals(high, low)
            && hero.Conditions.GetAllConditions().Count(c => c.Definition == frightened) == 2);
        await PlayQueuedConditions(session, hero);
        Check($"both applied: the row shows Frightened 2 ({Mark()})", Mark() == "Frightened 2");

        using (session.Runtime.Enter()) hero.Conditions.RemoveConditionInstance(high.InstanceId);
        await PlayQueuedConditions(session, hero);
        Check($"the higher one ended: the row shows Frightened 1 ({Mark()})", Mark() == "Frightened 1");

        using (session.Runtime.Enter()) hero.Conditions.RemoveConditionInstance(low.InstanceId);
        await PlayQueuedConditions(session, hero);
        Check($"the last one ended: no Frightened mark ({Mark()})", Mark() == "none");
    }

    /// <summary>Every player command flushes the runner afterwards, a refused one too, so the condition
    /// changes it holds play through the scene. End Take Cover is refused while the hero has not taken cover.</summary>
    private static Task PlayQueuedConditions(CombatSession session, ICharacter hero)
        => session.PlayerActions.ExecuteSelfSkill(hero, "end-take-cover");

    /// <summary>A row follows the HP the bar shows, not the engine's live HP.</summary>
    private void CheckShownHp(CombatScene scene)
    {
        var hero = scene.Session!.Team1[0];
        var visual = scene.RowUnit(hero.UniqueId)!;
        int max = hero.Health.MaxHP;
        int Row() => scene.TimelineRows.First(r => r.Id == hero.UniqueId).Hp;

        hero.Health.SetCurrentHP(hero.Health.CurrentHP - 5);
        scene.RefreshTurnRows();
        Check($"engine HP {hero.Health.CurrentHP}: the row keeps the shown HP {max}", Row() == max);
        visual.UpdateHealthBar(hp: max - 2);
        int renders = scene.TurnRowRenderCount;
        scene.RefreshTurnRows();
        Check($"the bar shows {max - 2} while it interpolates: the row shows {max - 2}", Row() == max - 2);
        Check("that change renders the strip once", scene.TurnRowRenderCount == renders + 1);
        scene.RefreshTurnRows();
        Check("an unchanged refresh renders nothing", scene.TurnRowRenderCount == renders + 1);
        visual.UpdateHealthBar();
        scene.RefreshTurnRows();
        Check("the row reaches the engine HP once the bar shows it", Row() == hero.Health.CurrentHP);
    }

    /// <summary>The engine drops a dead creature from the order at once; its row stays until its
    /// CreatureDied has played.</summary>
    private void CheckDeathRemoval(CombatScene scene)
    {
        var rat = scene.Session!.Team2.First(e => e.Health.IsAlive);
        Check("the rat has a row", scene.TimelineRows.Any(r => r.Id == rat.UniqueId));
        rat.Health.SetCurrentHP(0);
        Check("the engine dropped the rat from its order", scene.Session.TurnOrder!.All(e => e.Character != rat));
        scene.RefreshTurnRows();
        Check("the row stays while the death has not played", scene.TimelineRows.Any(r => r.Id == rat.UniqueId));
        scene.AfterPresented(new BattleEvent { Type = BattleEventType.CreatureDied, Source = rat });
        Check("the row goes when CreatureDied plays", scene.TimelineRows.All(r => r.Id != rat.UniqueId));
        Check("three rows remain", scene.TimelineRows.Count == 3);
    }

    /// <summary>A delayer shows right after the combatant it returns after, and the strip starts at
    /// the actor.</summary>
    private async Task CheckDelayedTurn(CombatScene scene)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        Check("the hero may delay", session.DelayBlockedReason(hero) == null);
        var anchors = session.GetDelayAnchors();
        Check("the hero has a delay anchor", anchors.Count > 0);
        if (anchors.Count == 0) return;
        var anchor = anchors[^1];
        session.RequestDelay(anchor);
        await WaitFor(() => session.IsDelayed(hero));
        Check("the hero is delayed", session.IsDelayed(hero));
        await WaitFrames(5);

        var rows = scene.TimelineRows;
        Print("rows after the delay", rows.Select(r => $"{r.Name}{(r.IsDelayed ? "(delayed)" : "")}{(r.IsCurrent ? "(current)" : "")}"));
        Check("the strip starts at the actor", rows[0].IsCurrent && rows[0].Id == session.CurrentActor!.UniqueId);
        int delayed = rows.ToList().FindIndex(r => r.Id == hero.UniqueId && r.IsDelayed);
        Check("the delayed hero has a row", delayed >= 0);
        if (delayed < 0) return;
        Check($"the delayed row follows its anchor {anchor.Name}", rows[(delayed + rows.Count - 1) % rows.Count].Id == anchor.UniqueId);
        var expected = ExpectedIds(session);
        Check("the row order matches the engine order with delayers after their anchors",
            rows.Select(r => r.Id).SequenceEqual(expected));
        scene.RefreshTurnRows();
        Check("a refresh keeps that order", scene.TimelineRows.Select(r => r.Id).SequenceEqual(expected));
    }

    private static List<int> ExpectedIds(CombatSession session)
    {
        var ids = new List<int>();
        var delayed = session.DelayedEntries ?? Array.Empty<PF2e.TurnManagement.TurnEntry>();
        foreach (var entry in session.TurnOrder!)
        {
            ids.Add(entry.Character.UniqueId);
            ids.AddRange(delayed.Where(d => d.ReturnAfter == entry.Character).Select(d => d.Character.UniqueId));
        }
        int current = ids.IndexOf(session.CurrentActor!.UniqueId);
        return ids.Skip(current).Concat(ids.Take(current)).ToList();
    }

    private static void Print(string run, int iterations, int refreshes, int renders, long bytes)
        => GD.Print($"[TurnRows] {run}: {iterations} iterations, {refreshes} refresh calls, {renders} strip renders, {bytes} bytes allocated");

    private static void Print(string label, IEnumerable<string> items)
        => GD.Print($"[TurnRows] {label}: {string.Join(" > ", items)}");

    private async Task WaitFrames(int count)
    {
        for (int i = 0; i < count; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    private async Task WaitFor(Func<bool> done)
    {
        for (float waited = 0; !done() && waited < TurnWaitSeconds; waited += PollSeconds)
            await ToSignal(GetTree().CreateTimer(PollSeconds), SceneTreeTimer.SignalName.Timeout);
    }
}
