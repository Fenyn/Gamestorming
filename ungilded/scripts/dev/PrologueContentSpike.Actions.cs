using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Actions;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Grid;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// The pregens' actions on the Encounter 4 board, heroes first. The Player: effective Speed reaches
/// the move bands, Sudden Charge walks tile by tile and presents its Strike, a charge with no tile
/// in reach is refused with no action spent, a condition that forbids actions empties the Strike
/// targets, and a Stride off a 10-foot ledge deals fall damage. The Friend: Quick Vial makes a bomb
/// that is gone at the turn end, a dropped dagger comes back with Pick Up, Administer First Aid
/// targets a bleeding hero, and neither pregen has Battle Medicine.
/// </summary>
public partial class PrologueContentSpike
{
    private const string SuddenCharge = "sudden-charge";
    private const string QuickVial = "quick-vial";
    private const string PickUp = "pick-up";
    private const string FirstAid = "administer-first-aid";
    private const string BattleMedicine = "battle-medicine";

    private readonly List<BattleEvent> _events = new();

    private async Task CheckActionsInScene()
    {
        var scene = CombatScene!.Instantiate<CombatScene>();
        AddChild(scene);
        scene.AutoEndTurn = false;
        try
        {
            scene.StartEncounter(PrologueMaps.Encounter4().BuildSetup(CombatSeed) with { FixedInitiative = true });
            var session = scene.Session!;
            session.EventPresented += _events.Add;
            var player = session.Team1.First(c => c.Id == PrologueCast.PlayerId);
            var friend = session.Team1.First(c => c.Id == PrologueCast.FriendId);

            if (!await WaitTurn(scene, player)) { Check("the Player's turn starts", false); return; }
            await PlayerActions(scene, session, player);
            session.RequestEndPlayerTurn();
            if (!await WaitTurn(scene, friend)) { Check("the Friend's turn starts", false); return; }
            await FriendActions(scene, session, player, friend);
        }
        finally
        {
            scene.EndHostedEncounter();
            scene.QueueFree();
        }
    }

    private async Task PlayerActions(CombatScene scene, CombatSession session, ICharacter player)
    {
        using var entered = session.Runtime!.Enter();
        var exec = session.PlayerActions;
        var entries = exec.GetSkillEntries(player);
        Check("the Player has no Battle Medicine chip (no feat, no healer's toolkit)", entries.All(e => e.ActionId != BattleMedicine));
        Check("the Player has the Administer First Aid chip (trained in Medicine)", entries.Any(e => e.ActionId == FirstAid));

        // A2-5: a status penalty to Speed reaches the move bands.
        int tiles = exec.GetReachableTiles(player).Count;
        var slow = Guid.NewGuid();
        player.Modifiers.AddModifier(new ConditionModifier { Source = "Spike", SourceInstanceId = slow,
            TargetStat = StatType.Speed, Type = ModifierType.Status, Value = -10 });
        int slowed = exec.GetReachableTiles(player).Count;
        Check($"a -10 ft status penalty shrinks the Stride band ({tiles} → {slowed} tiles, Speed {StatsCalculator.GetEffectiveSpeed(player)} ft)",
            StatsCalculator.GetEffectiveSpeed(player) == 15 && slowed < tiles);

        // A2-1: no charge without a tile in reach. At the 5 ft minimum Speed a double Stride covers
        // 2 tiles, so the farthest foe has none.
        var slower = Guid.NewGuid();
        player.Modifiers.AddModifier(new ConditionModifier { Source = "Spike", SourceInstanceId = slower,
            TargetStat = StatType.Speed, Type = ModifierType.Status, Value = -20 });
        var far = session.Team2.OrderByDescending(e => Chebyshev(e.GridPosition, player.GridPosition)).First();
        int span = MovementActions.SpeedInTiles(player) * 2;
        int before = player.Actions!.TotalActionsRemaining;
        bool refused = Chebyshev(far.GridPosition, player.GridPosition) > span + 1 && await exec.ExecuteSuddenCharge(player, far) == ActionExecutionResult.Rejected;
        Check($"Sudden Charge at a foe with no tile in reach is refused and spends nothing (charge {span} tiles, foe "
            + $"{Chebyshev(far.GridPosition, player.GridPosition)} away)",
            refused && player.Actions.TotalActionsRemaining == before
            && !exec.GetSkillTargets(player, SuddenCharge).Tiles.Contains(far.GridPosition));
        player.Modifiers.RemoveModifier(slower);
        player.Modifiers.RemoveModifier(slow);

        var targets = exec.GetSkillTargets(player, SuddenCharge).Tiles;
        var foe = session.Team2.Where(e => e.CreatureStats?.CreatureId == PrologueBestiary.DireSewerRatId
                && targets.Contains(e.GridPosition) && !Adjacent(player, e))
            .OrderBy(e => Chebyshev(e.GridPosition, player.GridPosition)).FirstOrDefault();
        Check($"a Dire Sewer Rat out of reach is a Sudden Charge target ({targets.Count} target tiles)", foe != null);
        if (foe == null) return;

        _events.Clear();
        var start = player.GridPosition;
        bool charged = await exec.ExecuteSuddenCharge(player, foe) == ActionExecutionResult.Completed;
        await WaitSeconds(PollSeconds);
        int steps = _events.Count(e => e.Type == BattleEventType.MovementStep && ReferenceEquals(e.Source, player));
        var attack = _events.FirstOrDefault(e => e.Type == BattleEventType.AttackRolled && ReferenceEquals(e.Source, player));
        GD.Print($"[Prologue] Sudden Charge: {start.x},{start.y} → {player.GridPosition.x},{player.GridPosition.y}, "
            + $"{steps} steps, {attack?.Description}");
        Check($"Sudden Charge walks tile by tile into reach ({steps} MovementStep events)",
            charged && steps >= Chebyshev(start, player.GridPosition) && steps > 0 && Adjacent(player, foe));
        Check("Sudden Charge presents its Strike as an AttackRolled with a degree",
            attack != null && ReferenceEquals(attack.Target, foe) && attack.Degree != null);
        Check($"Sudden Charge spends 2 actions and the Flourish ({player.Actions.TotalActionsRemaining} left)",
            player.Actions.TotalActionsRemaining == before - 2 && player.Combat?.UsedFlourishThisTurn == true);

        // A2-8: the Strike's CanPerform reads condition restrictions.
        if (foe.Health.IsAlive)
        {
            Check("an adjacent foe is a Strike target", exec.GetStrikeTargets(player).Contains(foe));
            var paralyzed = ConditionDatabase.Instance!.Paralyzed;
            player.Conditions.AddCondition(paralyzed);
            Check("a paralyzed Player has no Strike targets", exec.GetStrikeTargets(player).Count == 0);
            player.Conditions.RemoveCondition(paralyzed);
        }

        await CheckFall(session, player);
    }

    /// <summary>A2-6: the Player's tile is raised 10 ft and he Strides off it.</summary>
    private async Task CheckFall(CombatSession session, ICharacter player)
    {
        var exec = session.PlayerActions;
        var dest = exec.GetReachableTiles(player).Where(t => Chebyshev(t, player.GridPosition) == 1)
            .OrderBy(t => t.x).ThenBy(t => t.y).Cast<PF2eVec?>().FirstOrDefault();
        var tile = session.Grid.GetTile(player.GridPosition);
        Check("the Player has a free tile beside him for the fall check", dest != null && tile != null);
        if (dest is not { } landing || tile == null) return;

        var ledge = tile.CornerHeights;
        int landingUnits = session.Grid.GetTile(landing)?.EffectiveHeight ?? 0;
        tile.CornerHeights = TileCornerHeights.Flat(landingUnits + TileCornerHeights.FallDamageThreshold * TileCornerHeights.UnitsPerElevation);
        int fallFeet = FallExecutor.FallFeetForDrop(session.Grid, player.GridPosition, landing);
        int hp = player.Health.CurrentHP;
        _events.Clear();
        try { await exec.ExecuteStride(player, landing); }
        finally { tile.CornerHeights = ledge; }
        await WaitSeconds(PollSeconds);
        int expected = fallFeet / 2;
        bool shown = _events.Any(e => e.Type == BattleEventType.DamageDealt && ReferenceEquals(e.Target, player)
            && e.Damage?.Cause == DamageCause.Fall);
        Check($"a Stride off a 10-foot ledge deals {expected} fall damage, knocks the Player prone and shows the damage "
            + $"(HP {hp} → {player.Health.CurrentHP})",
            fallFeet == 10 && player.Health.CurrentHP == hp - expected && player.Conditions.HasCondition(Condition.Prone) && shown);
    }

    private async Task FriendActions(CombatScene scene, CombatSession session, ICharacter player, ICharacter friend)
    {
        using var entered = session.Runtime!.Enter();
        var exec = session.PlayerActions;
        var entries = exec.GetSkillEntries(friend);
        Check("the Friend has no Battle Medicine chip", entries.All(e => e.ActionId != BattleMedicine));
        var quick = entries.FirstOrDefault(e => e.ActionId == QuickVial);
        Check("the Friend's Quick Alchemy chip is live", quick is { Castable: true });

        // Administer First Aid on a bleeding hero, while the Friend can still pay for it.
        friend.Conditions.ApplyPersistentDamage(new DiceFormula(1, 4, 0), DamageType.Bleed, player);
        var aid = exec.GetSkillTargets(friend, FirstAid).Tiles;
        Check($"Administer First Aid targets the bleeding Friend ({aid.Count} tiles)", aid.Contains(friend.GridPosition));

        int actions = friend.Actions!.TotalActionsRemaining;
        await exec.ExecuteSelfSkill(friend, QuickVial);
        var inventory = friend.Equipment.Consumables;
        Check($"Quick Alchemy spends 1 action and makes a Quick Vial the bomb list offers ({inventory.GetCount(AlchemicalItems.QuickVialId)})",
            inventory.GetCount(AlchemicalItems.QuickVialId) == 1 && friend.Actions.TotalActionsRemaining == actions - 1
            && exec.GetSkillEntries(friend).Any(e => e.ActionId == BombActions.IdFor(AlchemicalItems.QuickVial())));

        // Pick Up: Unconscious drops the dagger; the chip puts it back in hand.
        var unconscious = ConditionDatabase.Instance!.Unconscious;
        friend.Conditions.AddCondition(unconscious);
        bool dropped = friend.Equipment.MainHandWeapon == null;
        friend.Conditions.RemoveCondition(unconscious);
        bool listed = exec.GetSkillEntries(friend).Any(e => e.ActionId == PickUp);
        actions = friend.Actions.TotalActionsRemaining;
        await exec.ExecuteSelfSkill(friend, PickUp);
        Check($"Unconscious drops the dagger, Pick Up is offered and takes it back for 1 action (dropped {dropped}, listed {listed})",
            dropped && listed && friend.Equipment.MainHandWeapon != null && friend.Actions.TotalActionsRemaining == actions - 1
            && exec.GetSkillEntries(friend).All(e => e.ActionId != PickUp));

        aid = exec.GetSkillTargets(friend, FirstAid).Tiles;
        Check($"Administer First Aid costs 2 actions, so it has no target with {friend.Actions.TotalActionsRemaining} left ({aid.Count} tiles)",
            friend.Actions.TotalActionsRemaining == 1 && aid.Count == 0);

        session.RequestEndPlayerTurn();
        await WaitFor(() => !ReferenceEquals(session.CurrentActor, friend));
        Check("the Quick Vial is gone at the end of the Friend's turn", inventory.GetCount(AlchemicalItems.QuickVialId) == 0);
    }

    private async Task<bool> WaitTurn(CombatScene scene, ICharacter hero)
    {
        await WaitFor(() => scene.IsPlayerTurn && ReferenceEquals(scene.Session?.CurrentActor, hero)
            && scene.Controller is { CanAcceptOrders: true });
        return ReferenceEquals(scene.Session?.CurrentActor, hero);
    }

    private async Task WaitFor(Func<bool> done)
    {
        for (float waited = 0; !done() && waited < TurnWaitSeconds; waited += PollSeconds)
            await WaitSeconds(PollSeconds);
    }

    private static bool Adjacent(ICharacter a, ICharacter b)
        => FlankingCalculator.IsWithinReach(a.GridPosition, a.TileWidth, b.GridPosition, b.TileWidth, 1);
}
