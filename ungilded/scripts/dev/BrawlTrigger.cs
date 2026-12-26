using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.AI;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public enum BrawlRolls { Favourable, High, Low, Random }

/// <summary>
/// Makes a creature use one ability on a hero's turn, through the same planner and executor as its own turn, so
/// the clip, the effect and the result are the game's. It first sets up what the ability needs: a place beside
/// the target, the Strike that opens it, or a hold. The engine keeps those steps private, so they are called by reflection.
/// </summary>
internal sealed partial class BrawlTrigger(CombatScene scene)
{
    private const BindingFlags Hidden = BindingFlags.Static | BindingFlags.Instance | BindingFlags.NonPublic;
    private const int HighRoll = 18, LowRoll = 3, QueuedRolls = 40, FullTurn = 3;

    private CombatSession Session => scene.Session!;

    /// <summary>Plays <paramref name="ability"/>. Returns what happened, or why it could not be used.</summary>
    public async Task<string> Play(ICharacter creature, BrawlAbility ability, ICharacter target, BrawlRolls rolls)
    {
        string result = "";
        await InFight(async () =>
        {
            Refresh(creature);
            result = ability.Action is { } action ? await Use(creature, action, target, rolls) : await Provoke(creature, ability, target, rolls);
        });
        return $"{ability.Name}: {result}";
    }

    public Task Hold(ICharacter creature, ICharacter target) => InFight(() =>
    {
        PlaceAt(creature, target, gap: 0);
        Grapple(creature, target);
        return Task.CompletedTask;
    });

    public Task Kill(ICharacter creature) => InFight(() =>
    {
        creature.Actions.RestoreReaction();
        creature.Health.TakeDamage(new DamageResult { TotalDamage = creature.Health.MaxHP * 2 + creature.Health.TempHP, DamageType = DamageType.Slashing });
        return Task.CompletedTask;
    });

    private Task InFight(Func<Task> work) => Session.Run(async () =>
    {
        try
        {
            await work();
            await Field<BattleRunner>("_runner").FlushAsync();
        }
        finally { Session.Runtime?.Random.ClearAllOverrides(); }
    });

    private async Task<string> Use(ICharacter creature, BaseAction action, ICharacter target, BrawlRolls rolls)
    {
        if (!Ready(creature, action, target) && !await Prepare(creature, action, target)) return Reason(creature, action, target);
        var start = creature.GridPosition;
        var found = Plan(creature, action, target, onlyTarget: true);
        if (found == null && Hostile(creature, target))
        {
            PlaceAt(creature, target, gap: 0);
            found = Plan(creature, action, target, onlyTarget: true);
            if (found == null) Move(creature, start);
        }
        found ??= Plan(creature, action, target, onlyTarget: false);
        var nodes = found?.Nodes ?? new List<AIActionNode> { Direct(action, target) };
        if (found == null && Hostile(creature, target)) PlaceAt(creature, target, gap: 0);
        foreach (var node in nodes.SkipLast(1)) await Execute(creature, node, found?.Context);

        creature.Actions.RefillActions();
        int before = creature.Actions.TotalActionsRemaining, sequence = creature.Combat.ActionSequence;
        Queue(rolls, AttackRolls(action, nodes[^1]));
        await Execute(creature, nodes[^1], found?.Context);
        return creature.Actions.TotalActionsRemaining < before || creature.Combat.ActionSequence != sequence
            ? "used" : Reason(creature, action, target);
    }

    private static bool Ready(ICharacter creature, BaseAction action, ICharacter target)
        => action.CanPerform(creature, target) || action.CanPerform(creature);

    /// <summary>The Strike the ability has to follow, then a hold on the target.</summary>
    private async Task<bool> Prepare(ICharacter creature, BaseAction action, ICharacter target)
    {
        PlaceAt(creature, target, gap: 0);
        if (Ready(creature, action, target)) return true;
        foreach (var strike in Openers(creature, action))
        {
            Session.Runtime!.Random.ClearAllOverrides();
            Session.Runtime!.Random.EnqueueD20(HighRoll);
            creature.Actions.RefillActions();
            await Execute(creature, Direct(strike, target), null);
            Session.Runtime!.Random.ClearAllOverrides();
            creature.Actions.RefillActions();
            if (Ready(creature, action, target)) return true;
        }
        Grapple(creature, target);
        await Field<BattleRunner>("_runner").FlushAsync();
        return Ready(creature, action, target);
    }

    private static IEnumerable<StrikeAction> Openers(ICharacter creature, BaseAction action)
    {
        object? follows = action is MonsterAbilityAction ? typeof(MonsterAbilityAction).GetProperty("Follows", Hidden)?.GetValue(action) : null;
        var opens = follows?.GetType().GetMethod("Opens", Hidden);
        string effect = action switch { MonsterGrabAction => "grab", MonsterManeuverAction => action.ActionId, _ => "" };
        var strikes = creature.CreatureStats!.SourceDefinition.AvailableActions.OfType<StrikeAction>().Where(s => s.CreatureStrikeIndex >= 0);
        return strikes.Where(s => creature.CreatureStats.GetStrike(s.CreatureStrikeIndex) is { } strike
            && (opens?.Invoke(follows, new object[] { strike }) is true
                || effect.Length > 0 && strike.AttackEffects?.Any(e => e.Contains(effect, StringComparison.OrdinalIgnoreCase)) == true)).ToList();
    }

    /// <summary>The planner's best way to use the ability with only it and moves to choose from. It tries the fewest actions first.</summary>
    private (List<AIActionNode> Nodes, AIContext Context)? Plan(ICharacter creature, BaseAction action, ICharacter target, bool onlyTarget)
    {
        for (int actions = Math.Max(1, action.Cost.ActionCount); actions <= FullTurn; actions++)
        {
            var context = AIContextBuilder.Build(creature, Session.Grid, Session.Runtime);
            context.AvailableActions = context.AvailableActions
                .Where(a => ReferenceEquals(a, action) || a is StrideAction or StepAction or StandAction or CrawlAction).ToArray();
            if (!context.AvailableActions.Contains(action)) context.AvailableActions = context.AvailableActions.Append(action).ToArray();
            context.ActionsRemaining = actions;
            context.Intelligence = IntelligenceLevel.Moderate;
            context.CurrentStrategy = action is SpellAction ? CombatStrategy.Casting : CombatStrategy.Aggressive;
            var plans = PlanGenerator.GeneratePlans(context);
            TurnPlanEvaluator.ScoreAllPlans(plans, context);
            var best = plans.Where(p => p.Nodes != null)
                .Select(p => (Plan: p, At: p.Nodes.FindIndex(n => ReferenceEquals(n.Action, action))))
                .Where(p => p.At >= 0 && (!onlyTarget || Aims(p.Plan.Nodes[p.At], creature, target)))
                .OrderBy(p => p.At).ThenByDescending(p => p.Plan.Score).FirstOrDefault();
            if (best.Plan != null) return (best.Plan.Nodes.Take(best.At + 1).ToList(), context);
        }
        return null;
    }

    /// <summary>True when the use reaches the target, or is for the creature or its own side alone.</summary>
    private static bool Aims(AIActionNode node, ICharacter creature, ICharacter target)
    {
        var reached = new List<ICharacter>();
        if (node.Target != null) reached.Add(node.Target);
        if (node.AdditionalTargets != null) reached.AddRange(node.AdditionalTargets);
        if (node.Use != null)
        {
            reached.AddRange(node.Use.Targets);
            reached.AddRange(node.Use.Steps.Where(s => s.StrikeTarget != null).Select(s => s.StrikeTarget));
        }
        if (node.AreaAffectedTiles?.Contains(target.GridPosition) == true) return true;
        return reached.Contains(target) || node.AreaEnemyCount == 0 && reached.All(r => r.TeamId == creature.TeamId);
    }

    private static AIActionNode Direct(BaseAction action, ICharacter target) => new()
    {
        Type = action switch { StrikeAction => AIActionType.Strike, SpellAction => AIActionType.Spell, _ => AIActionType.SpecialAbility },
        Action = action, ActionCost = action.Cost.ActionCount, Target = target, DebugLabel = action.ActionName,
    };

    private async Task Execute(ICharacter creature, AIActionNode node, AIContext? context)
    {
        context ??= AIContextBuilder.Build(creature, Session.Grid, Session.Runtime);
        var run = typeof(AITurnExecutor).GetMethod("ExecuteNode", Hidden)
            ?? throw new MissingMethodException(nameof(AITurnExecutor), "ExecuteNode");
        await (Task)run.Invoke(Field<AITurnExecutor>("_ai"), new object[] { node, creature, context })!;
    }

    /// <summary>A new turn for the creature: actions, reaction, recharges, uses and spell slots.</summary>
    private static void Refresh(ICharacter creature)
    {
        creature.Combat.ResetTurnState();
        creature.Actions.RefillActions();
        creature.Actions.RestoreReaction();
        creature.CooldownTracker?.ClearAll();
        creature.CooldownTracker?.ResetDailyUses();
        creature.Spellcasting?.RefillSlots();
        creature.Spellcasting?.RefillFocusPoints();
    }

    private static bool AttackRolls(BaseAction action, AIActionNode node) => action switch
    {
        SpellAction spell => spell.Spell?.DefenseType == SpellDefenseType.SpellAttack,
        StrikeAction or MonsterGrabAction or MonsterManeuverAction or MonsterActivityAction => true,
        _ => node.Use?.Steps.Any(s => s.StrikeTarget != null) == true,
    };

    /// <summary>Favourable: a use with an attack roll rolls high, any other rolls low so that saves fail.</summary>
    private void Queue(BrawlRolls rolls, bool attack)
    {
        if (rolls == BrawlRolls.Random) return;
        int roll = rolls switch { BrawlRolls.High => HighRoll, BrawlRolls.Low => LowRoll, _ => attack ? HighRoll : LowRoll };
        Session.Runtime!.Random.EnqueueD20(Enumerable.Repeat(roll, QueuedRolls).ToArray());
    }

    private static string Reason(ICharacter creature, BaseAction action, ICharacter target)
        => "not used. " + (action.GetValidationErrorMessage(creature, target) is { Length: > 0 } why ? why : "Its requirements are not met.");

    private static bool Hostile(ICharacter creature, ICharacter target) => target.TeamId != creature.TeamId;

    private static void Grapple(ICharacter creature, ICharacter target)
        => typeof(GrappleAction).GetMethod("ApplyGrappleOutcome", Hidden)!
            .Invoke(null, new object?[] { creature, target, DegreeOfSuccess.Success, null, (Action)(() => { }) });

    /// <summary>Puts the creature <paramref name="gap"/> squares from the target, on the free space nearest to it.</summary>
    private void PlaceAt(ICharacter creature, ICharacter target, int gap)
    {
        int Distance(PF2eVec at) => AreaCalculator.GetPF2eDistance(at, creature.TileWidth, target.GridPosition, target.TileWidth);
        if (Distance(creature.GridPosition) == gap + 1) return;
        var from = creature.GridPosition;
        var spots = Session.Grid.AllTiles.Select(t => t.GridPosition)
            .Where(p => Distance(p) == gap + 1 && Session.Grid.CanCreatureFit(p, creature.TileWidth, creature))
            .OrderBy(p => (p.x - from.x) * (p.x - from.x) + (p.y - from.y) * (p.y - from.y)).ToList();
        if (spots.Count > 0) Move(creature, spots[0]);
    }

    private void Move(ICharacter creature, PF2eVec to)
    {
        if (creature.GridPosition == to) return;
        Session.Grid.MoveCreature(creature, to);
        scene.SnapUnitVisual(creature);
    }

    private T Field<T>(string name) => (T)typeof(CombatSession).GetField(name, Hidden)!.GetValue(Session)!;
}
