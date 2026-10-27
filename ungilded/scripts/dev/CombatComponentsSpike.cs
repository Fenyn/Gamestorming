using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Autoload;
using Ungilded.Combat;
using Godot;
using PF2e.Core;

namespace Ungilded.Dev;

/// <summary>
/// Checks the combat scene's components across encounters. One scene runs the harness fight,
/// starts a second fight while the first is mid-turn, tears down, and starts a third. It checks
/// that the encounter owner holds exactly the running session, that the board holds only the running
/// encounter's tokens, that the HUD selection follows hover and party focus and resets on each
/// start, and that every presented hit or heal leaves the bars on its pool at the HP its typed
/// outcome recorded.
/// </summary>
public partial class CombatComponentsSpike : SpikeBase
{
    [Export] public PackedScene? CombatScene { get; set; }
    [Export] public int StartLevel { get; set; } = 2;
    [Export] public int CombatSeed { get; set; } = 1337;

    /// <summary>Presented hit or heal events to check before the second fight starts.</summary>
    [Export] public int HpEventsWanted { get; set; } = 2;

    /// <summary>Seconds to wait for a hero turn or for the hit events.</summary>
    [Export] public float TurnWaitSeconds { get; set; } = 90f;

    [Export] public float PollSeconds { get; set; } = 0.1f;

    private CombatBoard _board = null!;
    private int _hpEvents;
    private readonly List<string> _hpMismatches = new();

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);
        if (CombatScene == null) { AbortFail("[Components] CombatScene not assigned."); return; }

        var scene = CombatScene.Instantiate<CombatScene>();
        AddChild(scene);
        var owner = scene.GetNode<EncounterOwner>("%EncounterOwner");
        _board = scene.GetNode<CombatBoard>("%CombatBoard");
        var selection = scene.GetNode<HudSelection>("%HudSelection");
        var cards = scene.GetNode<UnitCardProjector>("%UnitCardProjector");
        var unitLayer = scene.GetNode<Node3D>("%UnitLayer");
        Check("no session runs before the first encounter", owner.Session == null && !owner.Running);

        var first = Start(scene, data, CombatSeed);
        if (first == null) return;
        CheckOwned(scene, owner, unitLayer, first, "first");
        await WaitFor(() => first.PlayerTurnActive);
        Check("the first encounter reaches a hero turn with the command menu shown",
            first.PlayerTurnActive && scene.IsPlayerTurn && scene.CommandBar.Visible);
        CheckStrip(scene, first, "first");
        CheckSelection(scene, selection, cards, first);
        await CheckOutcomeBars(scene, first);

        var second = Start(scene, data, CombatSeed + 1);
        if (second == null) return;
        Check("re-entry replaces the session", !ReferenceEquals(first, second) && !owner.IsCurrent(first));
        CheckOwned(scene, owner, unitLayer, second, "second");
        CheckReset(selection, cards, "after re-entry");
        await WaitFor(() => scene.IsPlayerTurn);
        Check("the second encounter reaches a hero turn", scene.IsPlayerTurn);
        CheckStrip(scene, second, "second");

        scene.EndHostedEncounter();
        Check("teardown releases the session and the controller",
            owner.Session == null && owner.Controller == null && !owner.Running && scene.Session == null);
        Check("teardown frees every token and presenter registration",
            _board.Units.Count == 0 && scene.RegisteredUnitCount == 0 && unitLayer.GetChildCount() == 0);
        CheckReset(selection, cards, "after teardown");

        var third = Start(scene, data, CombatSeed + 2);
        if (third == null) return;
        CheckOwned(scene, owner, unitLayer, third, "third");
        await WaitFor(() => scene.IsPlayerTurn);
        Check("an encounter after teardown reaches a hero turn", scene.IsPlayerTurn);
        scene.EndHostedEncounter();
    }

    private CombatSession? Start(CombatScene scene, DataManager data, int seed)
    {
        var setup = HarnessEncounter.Build(data, StartLevel, generatedMap: false, HarnessEncounter.SewerBiome, 0, seed);
        if (setup == null) { Check($"the harness encounter builds (seed {seed})", false); return null; }
        scene.StartEncounter(setup);
        var session = scene.Session;
        Check($"seed {seed}: the encounter started a session", session != null);
        if (session != null)
            foreach (var hero in session.Team1) session.SetAutoReactions(hero, true);
        return session;
    }

    /// <summary>The encounter owner, the board, the presenter and the strip hold the running encounter and nothing else.</summary>
    private void CheckOwned(CombatScene scene, EncounterOwner owner, Node3D unitLayer, CombatSession session, string label)
    {
        var combatants = session.Team1.Concat(session.Team2).ToList();
        Check($"{label}: the encounter owner holds the running session and controller",
            owner.IsCurrent(session) && owner.Running && owner.Controller == scene.Controller);
        Check($"{label}: one token per combatant ({combatants.Count}), all of this encounter",
            _board.Units.Count == combatants.Count && unitLayer.GetChildCount() == combatants.Count
            && _board.Units.Values.All(v => combatants.Contains(v.Character)));
        Check($"{label}: the presenter holds the same {combatants.Count} units", scene.RegisteredUnitCount == combatants.Count);
        Check($"{label}: the strip lists no combatant of another encounter",
            scene.TimelineRows.All(r => combatants.Any(c => c.UniqueId == r.Id)));
    }

    private void CheckStrip(CombatScene scene, CombatSession session, string label)
    {
        var ids = session.Team1.Concat(session.Team2).Select(c => c.UniqueId).ToHashSet();
        Check($"{label}: at a hero turn the strip lists each of the {ids.Count} combatants once",
            scene.TimelineRows.Count == ids.Count && scene.TimelineRows.Select(r => r.Id).ToHashSet().SetEquals(ids));
    }

    /// <summary>Hover and party focus reach the selection and the cards.</summary>
    private void CheckSelection(CombatScene scene, HudSelection selection, UnitCardProjector cards, CombatSession session)
    {
        var rat = session.Team2.First(e => e.Health.IsAlive);
        scene.HoverTile(rat.GridPosition);
        Check("a hover on a rat selects it and shows its target card",
            selection.HoveredId == rat.UniqueId && ReferenceEquals(cards.TargetCardUnit, rat) && scene.TargetCard.Visible);
        scene.HoverTile(null);
        Check("ending the hover drops the target card", selection.HoveredId == null && cards.TargetCardUnit == null);

        var other = session.Team1.FirstOrDefault(h => h != session.CurrentActor && session.CanCommand(h));
        if (other == null) return;
        scene.FocusPartyMember(other.UniqueId);
        // While the command menu sits on the hero card, that card names the commanded actor and the
        // focused member goes to the target card. With the menu closed the hero card shows the focus.
        bool menuOpen = cards.ActionBar.Visible && session.CurrentActor is { TeamId: 1 };
        Check(menuOpen
                ? $"focusing {other.Name} with the menu open keeps the actor on the hero card and shows {other.Name} on the target card"
                : $"focusing {other.Name} puts it on the hero card",
            selection.FocusedMember == other.UniqueId && (menuOpen
                ? scene.InspectPanel.NameText == session.CurrentActor!.Name && ReferenceEquals(cards.TargetCardUnit, other)
                : scene.InspectPanel.NameText == other.Name));
    }

    private void CheckReset(HudSelection selection, UnitCardProjector cards, string label)
    {
        Check($"{label}: the selection is clear",
            selection.HoveredId == null && selection.FocusedMember == null && selection.PlayerTargetId == null
            && selection.ActionTargetId == null && selection.ReactorId == null && !selection.PromptOpen && !selection.Finished);
        Check($"{label}: the band cards show no unit", cards.ActorCardUnit == null && cards.TargetCardUnit == null);
    }

    /// <summary>The heroes play on AI until hits land; each presented hit or heal must leave the
    /// bars on its pool at the HP of the pool's last outcome in that event.</summary>
    private async Task CheckOutcomeBars(CombatScene scene, CombatSession session)
    {
        session.EventPresented += OnPresented;
        scene.SetAllPlayerAi(true);
        await WaitFor(() => _hpEvents >= HpEventsWanted || session.CurrentActor == null);
        session.EventPresented -= OnPresented;
        foreach (string mismatch in _hpMismatches) GD.Print($"  [Components] {mismatch}");
        Check($"{_hpEvents} presented hit or heal events left each bar at its outcome's HP",
            _hpEvents > 0 && _hpMismatches.Count == 0);
    }

    private void OnPresented(BattleEvent evt)
    {
        if (evt.Type is not (BattleEventType.DamageDealt or BattleEventType.Healed)) return;
        var last = new Dictionary<PF2e.CharacterComponents.Health, (int Before, int After)>();
        foreach (var outcome in evt.Outcomes)
        {
            if (outcome is DamageOutcome { Pool: { } hurt } damage) last[hurt] = (damage.HpBefore, damage.HpAfter);
            else if (outcome is HealingOutcome { Pool: { } healed } healing) last[healed] = (healing.HpBefore, healing.HpAfter);
        }
        if (last.Count == 0) return;
        _hpEvents++;
        foreach (var (pool, hp) in last)
        {
            int expected = hp.Before <= 0 && hp.After <= 0 && pool.CurrentHP > 0 ? pool.CurrentHP : hp.After;
            foreach (var visual in _board.Units.Values.Where(v => ReferenceEquals(v.Character.Health, pool)))
                if (visual.ShownHp != expected)
                    _hpMismatches.Add($"{evt.Type} on {visual.Character.Name}: bar {visual.ShownHp}, outcome {expected}");
        }
    }

    private async Task WaitFor(Func<bool> done)
    {
        for (float waited = 0; !done() && waited < TurnWaitSeconds; waited += PollSeconds)
            await ToSignal(GetTree().CreateTimer(PollSeconds), SceneTreeTimer.SignalName.Timeout);
    }
}
