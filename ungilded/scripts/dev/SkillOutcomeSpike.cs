using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Grid;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Catalog commands report resolution independently of skill success and action spending.</summary>
public partial class SkillOutcomeSpike : SpikeBase
{
    protected override async Task RunSpikeAsync(DataManager data)
    {
        foreach (var definition in SkillActionCatalog.All.Where(d => d.Mode is SkillExecutionMode.Self or SkillExecutionMode.Tile))
            Check($"{definition.Id}: explicit execution supported", definition.CreateAction().SupportsExplicitExecutionResults);

        foreach (string id in new[] { "stand", "demoralize", "pick-up" })
            await CheckDisrupted(id);
        await CheckResolvedFailure();
        await CheckStandValidation();
        await CheckShieldedStrideLimit();
        await CheckTwinParryCommand();
        await CheckSwipeCommand();
        await CheckFighterAttackCommands();
        await CheckFighterDefenseCommands();
        await CheckOffTurnFeatPicker();
        await CheckRemainingFighterCommands();
        await CheckLevelOneSharedFighterCommands();
        await CheckCompletedFighterRange();
        await CheckRogueLevelOneCommands();
        await CheckRogueLevelTwoCommands();
        await CheckRogueReactionPresentation();
        await CheckMinorMagic();
        await CheckUnderhandedAssault();
        await CheckRogueBatch();
        await CheckRogueMovementAndSeasons();
        await CheckFinalRogueLevelFour();
        await CheckRogueLevelSix();
        await CheckRogueFollowUps();
        await CheckCompletedRogueRange();
        await CheckBarbarianLevelOneCommands();
        await CheckBarbarianLevelTwoCommands();
        await CheckBarbarianLevelFourBatch();
        await CheckRemainingBarbarianLevelFour();
        await CheckBarbarianLevelSix();
        await CheckCompletedSorcererRange();
        CheckWizardFeatRange();
    }

    private async Task CheckDisrupted(string id)
    {
        using var arena = new Arena();
        if (id == "stand") arena.Actor.Conditions.AddCondition(ConditionDatabase.Instance.Prone);
        if (id == "pick-up") new DropHeldItemsConditionEffect().OnApply(null!, arena.Actor);
        arena.Actor.Conditions.AddCondition(new ConditionDefinition
        {
            Condition = Condition.Frightened, DisplayName = "Action check", ActionFlatCheckDC = 5,
        });
        int sequence = arena.Actor.Combat.ActionSequence;
        arena.Runtime.Random.EnqueueD20(1);
        var result = id == "demoralize"
            ? await arena.Executor.ExecuteSkillAction(arena.Actor, id, arena.Target.GridPosition)
            : await arena.Executor.ExecuteSelfSkill(arena.Actor, id);
        Check($"{id}: reports Disrupted", result == ActionExecutionResult.Disrupted);
        Check($"{id}: commits exactly once", arena.Actor.Actions.TotalActionsRemaining == 2
            && arena.Actor.Combat.ActionSequence == sequence + 1);
        Check($"{id}: no success event", !arena.Events.Any(e => e.Type == BattleEventType.ActionUsed));
        if (id == "stand") Check("disrupted Stand remains prone", arena.Actor.Conditions.HasCondition(Condition.Prone));
        if (id == "pick-up") Check("disrupted Pick Up leaves items dropped", arena.Runtime.DroppedItems.HasDroppedItems(arena.Actor));
        if (id == "demoralize") Check("disrupted Demoralize leaves target unchanged", !arena.Target.Conditions.HasCondition(Condition.Frightened));
    }

    private async Task CheckResolvedFailure()
    {
        using var arena = new Arena();
        arena.Runtime.Random.EnqueueD20(1);
        var result = await arena.Executor.ExecuteSkillAction(arena.Actor, "demoralize", arena.Target.GridPosition);
        Check("failed skill roll is Completed", result == ActionExecutionResult.Completed);
        Check("failed roll resolves without frightening target", !arena.Target.Conditions.HasCondition(Condition.Frightened));
        Check("resolved failed roll presents one action", arena.Events.Count(e => e.Type == BattleEventType.ActionUsed) == 1);
    }

    private async Task CheckStandValidation()
    {
        using var arena = new Arena();
        Check("already standing is Rejected", await arena.Executor.ExecuteSelfSkill(arena.Actor, "stand") == ActionExecutionResult.Rejected);
        Check("rejected Stand spends nothing", arena.Actor.Actions.TotalActionsRemaining == 3 && arena.Events.Count == 0);
        arena.Actor.Conditions.AddCondition(ConditionDatabase.Instance.Prone);
        Check("valid Stand is Completed", await arena.Executor.ExecuteSelfSkill(arena.Actor, "stand") == ActionExecutionResult.Completed);
        Check("completed Stand removes prone", !arena.Actor.Conditions.HasCondition(Condition.Prone));
        Check("completed Stand presents once", arena.Events.Count(e => e.Type == BattleEventType.ActionUsed) == 1);
    }

    private async Task CheckShieldedStrideLimit()
    {
        using var arena = new Arena();
        arena.Actor.Equipment.RaiseShield(arena.Actor);
        Check("unowned Shielded Stride has no destinations", arena.Executor.GetShieldedStrideTiles(arena.Actor).Count == 0);
        arena.Actor.Features.GrantFeature(new PF2e.RuleEvents.Features.ShieldedStrideFeature());
        var destination = new PF2eVec(1, 2 + ShieldedStrideAction.GetMaxDistanceTiles(arena.Actor));
        Check("Shielded Stride rejects beyond half Speed",
            await arena.Executor.ExecuteShieldedStride(arena.Actor, destination) == ActionExecutionResult.Rejected);
        Check("out-of-range Shielded Stride does not spend or move", arena.Actor.Actions.TotalActionsRemaining == 3
            && arena.Actor.GridPosition == new PF2eVec(1, 1) && arena.Events.Count == 0);
        arena.Actor.Modifiers.AddModifier(new ConditionModifier
        {
            TargetStat = StatType.Speed, Type = ModifierType.Status, Value = 10,
            Source = "Spike speed", SourceInstanceId = Guid.NewGuid(),
        });
        var boostedDestination = new PF2eVec(1, 1 + ShieldedStrideAction.GetMaxDistanceTiles(arena.Actor));
        Check("Shielded Stride preview uses effective speed", arena.Executor.GetShieldedStrideTiles(arena.Actor).Contains(boostedDestination));
        Check("owned Shielded Stride completes", await arena.Executor.ExecuteShieldedStride(arena.Actor, boostedDestination) == ActionExecutionResult.Completed);
        Check("Shielded Stride moves and commits once", arena.Actor.GridPosition == boostedDestination
            && arena.Actor.Actions.TotalActionsRemaining == 2);
    }

    private async Task CheckTwinParryCommand()
    {
        using var arena = new Arena();
        arena.Actor.Equipment.StowShield(arena.Actor);
        arena.Actor.Equipment.DrawOffHand(new PF2e.Equipment.WeaponDefinition { ItemName = "Spike dagger" });
        Check("unowned Twin Parry is rejected", await arena.Executor.ExecuteSelfSkill(arena.Actor, "twin-parry") == ActionExecutionResult.Rejected);
        var option = Ungilded.Freeplay.FreeplayOptions.Find("twin-parry-fighter");
        Check("Twin Parry is a level-four unlock", option.Level == 4 && !Ungilded.Freeplay.FreeplayOptions.StarterUnlocks.Contains(option.Id));
        arena.Actor.Features.GrantFeature(option.Factory());
        Check("Twin Parry delegates to Core", await arena.Executor.ExecuteSelfSkill(arena.Actor, "twin-parry") == ActionExecutionResult.Completed);
        Check("Twin Parry spends one action and grants AC", arena.Actor.Actions.TotalActionsRemaining == 2
            && arena.Actor.Modifiers.GetAllModifiers(StatType.AC).Any(m => m.Source == "Twin Parry"));
        arena.Actor.Equipment.StowOffHand();
        Check("Twin Parry ends when offhand is stowed", !arena.Actor.Modifiers.GetAllModifiers(StatType.AC).Any(m => m.Source == "Twin Parry"));
    }

    private async Task CheckSwipeCommand()
    {
        using var arena = new Arena();
        arena.Grid.MoveCreature(arena.Target, new PF2eVec(2, 1));
        var second = PrologueCast.BuildFriend(teamId: 2);
        arena.Grid.PlaceCreature(second, new PF2eVec(2, 2));
        arena.Register(second);
        arena.Actor.Features.GrantFeature(Ungilded.Freeplay.FreeplayOptions.Find("swipe-fighter").Factory());
        Func<ICharacter, IReadOnlyList<ICharacter>, Task<ICharacter>> choose = (_, options) => Task.FromResult(options.Single());
        arena.Runtime.Choices.TargetRequested += choose;
        try
        {
            int firstHp = arena.Target.Health.CurrentHP, secondHp = second.Health.CurrentHP;
            arena.Runtime.Random.EnqueueD20(20);
            Check("Swipe completes through the host catalog", await arena.Executor.ExecuteSkillAction(arena.Actor, "swipe", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Swipe damages both selected enemies", arena.Target.Health.CurrentHP < firstHp && second.Health.CurrentHP < secondHp);
            Check("Swipe commits two actions and two MAP attacks", arena.Actor.Actions.TotalActionsRemaining == 1 && arena.Actor.Combat.AttacksMadeThisTurn == 2);
            Check("Swipe presents secondary damage", arena.Events.Any(e => e.Type == BattleEventType.DamageDealt && e.Target == second));
        }
        finally { arena.Runtime.Choices.TargetRequested -= choose; }
    }

    private sealed class Arena : IDisposable
    {
        public PF2eCharacter Actor { get; } = PrologueCast.BuildPlayer();
        public PF2eCharacter Target { get; } = PrologueCast.BuildFriend(teamId: 2);
        public List<BattleEvent> Events { get; } = new();
        public PlayerActionExecutor Executor { get; }
        public BattleGrid Grid { get; } = BattleGrid.CreateFlat(12, 12);
        public void Register(ICharacter actor) => _scope.Registry.Register(actor);

        /// <summary>The encounter's runtime. It stays entered for the check until disposal.</summary>
        public EncounterRuntime Runtime => _scope.Runtime;
        private readonly EngineEncounterScope _scope;
        private readonly IDisposable _entered;

        public Arena()
        {
            var grid = Grid;
            _scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
            _entered = _scope.Runtime.Enter();
            grid.PlaceCreature(Actor, new PF2eVec(1, 1));
            grid.PlaceCreature(Target, new PF2eVec(3, 1));
            _scope.Registry.Register(Actor);
            _scope.Registry.Register(Target);
            var runner = new BattleRunner(_scope.Runtime);
            runner.SetPresenter(e => { Events.Add(e); return Task.CompletedTask; });
            Executor = new PlayerActionExecutor(runner, grid, PresetSpells.Get);
            Actor.Actions.RefillActions();
        }

        public void Dispose()
        {
            _scope.Runtime.RecoverDroppedItems(Actor);
            _entered.Dispose();
            _scope.Dispose();
        }
    }
}
