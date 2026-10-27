using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Grid;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Presets;
using Ungilded.Rules;
using Ungilded.Freeplay;
using PF2e.Spellcasting;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class ClassBombResultsSpike : SpikeBase
{
    protected override async Task RunSpikeAsync(DataManager data)
    {
        await CheckClassState();
        await CheckHexDelegation();
        await CheckRosterStrike();
        await CheckCentralizedFeatCommands();
        await CheckComposite();
        foreach (string mode in new[] { "rejected", "disrupted", "miss" }) await CheckBomb(mode);
    }

    private async Task CheckClassState()
    {
        using var arena = new Arena(PresetCharacters.BuildThistle(1));
        var action = Class("hunt-prey");
        arena.Actor.Actions.TryConsumeActions(3);
        Check("Class action rejects unavailable cost", await action.ExecuteWithResultAsync(arena.Actor, arena.Target) == ActionExecutionResult.Rejected);
        Check("Rejected Hunt Prey leaves prey unset", WayfarerFeature.State(arena.Actor).Prey == null);
        arena.Actor.Actions.RefillActions();
        var condition = FlatCheck(arena.Actor);
        arena.Runtime.Random.EnqueueD20(1);
        Check("Class action reports condition disruption", await action.ExecuteWithResultAsync(arena.Actor, arena.Target) == ActionExecutionResult.Disrupted);
        Check("Disrupted Hunt Prey spends cost without setting prey", arena.Actor.Actions.TotalActionsRemaining == 2 && WayfarerFeature.State(arena.Actor).Prey == null);
        arena.Actor.Conditions.RemoveCondition(condition);
        Check("Class action completes", await action.ExecuteWithResultAsync(arena.Actor, arena.Target) == ActionExecutionResult.Completed);
        Check("Completed Hunt Prey sets the chosen target", WayfarerFeature.State(arena.Actor).Prey == arena.Target);
        Check("Duplicate Hunt Prey rejects", await action.ExecuteWithResultAsync(arena.Actor, arena.Target) == ActionExecutionResult.Rejected);
    }

    private async Task CheckHexDelegation()
    {
        using var arena = new Arena(Wayfarer("spore"));
        var action = Class("clinging-ice");
        var block = BlockConcentrate(arena.Actor);
        Check("Outer hex validation can pass before delegated spell validation", action.CanPerform(arena.Actor, arena.Target));
        Check("Hex propagates delegated rejection", await action.ExecuteWithResultAsync(arena.Actor, arena.Target) == ActionExecutionResult.Rejected);
        Check("Rejected delegated hex preserves HexUsed and cost", !WayfarerFeature.State(arena.Actor).HexUsed && arena.Actor.Actions.TotalActionsRemaining == 3);
        arena.Actor.Conditions.RemoveCondition(block);
        var condition = FlatCheck(arena.Actor);
        arena.Runtime.Random.EnqueueD20(1);
        Check("Hex propagates delegated disruption", await action.ExecuteWithResultAsync(arena.Actor, arena.Target) == ActionExecutionResult.Disrupted);
        Check("Attempted hex records its turn usage after commitment", WayfarerFeature.State(arena.Actor).HexUsed && arena.Actor.Actions.TotalActionsRemaining == 2);
        arena.Actor.Conditions.RemoveCondition(condition);
    }

    private async Task CheckRosterStrike()
    {
        using var arena = new Arena(PresetCharacters.BuildPlayer(10));
        var action = new PF2e.Actions.IntimidatingStrikeAction();
        var condition = FlatCheck(arena.Actor);
        arena.Runtime.Random.EnqueueD20(1);
        Check("Roster strike reports disrupted commitment", await action.ExecuteWithResultAsync(arena.Actor, arena.Target) == ActionExecutionResult.Disrupted);
        Check("Disrupted roster strike spends two actions but no attack", arena.Actor.Actions.TotalActionsRemaining == 1 && arena.Actor.Combat.AttacksMadeThisTurn == 0);
        arena.Actor.Conditions.RemoveCondition(condition);
        arena.Actor.Actions.RefillActions();
        arena.Runtime.Random.EnqueueD20(1);
        Check("Resolved roster strike miss is Completed", await action.ExecuteWithResultAsync(arena.Actor, arena.Target) == ActionExecutionResult.Completed);
        Check("Resolved roster strike accrues MAP", arena.Actor.Combat.AttacksMadeThisTurn == 1);
    }

    private async Task CheckComposite()
    {
        using var arena = new Arena(Wayfarer("hilde"));
        using var link = new EidolonLink(arena.Actor, arena.Grid, arena.Runner);
        arena.Grid.MoveCreature(arena.Target, new PF2eVec(3, 1));
        arena.Grid.MoveCreature(link.Eidolon, new PF2eVec(2, 1));
        var blocked = BlockConcentrate(arena.Actor);
        arena.Runtime.Random.EnqueueD20(1);
        Check("Paid Act Together with rejected inner spell is Disrupted", await Class("act-together").ExecuteWithResultAsync(arena.Actor, arena.Target) == ActionExecutionResult.Disrupted);
        Check("Composite preserves paid cost and usage", arena.Actor.Actions.TotalActionsRemaining == 1 && WayfarerFeature.State(arena.Actor).ActTogetherUsed);
        arena.Actor.Conditions.RemoveCondition(blocked);
        arena.Actor.Actions.RefillActions();
        arena.Target.Conditions.AddCondition(new ConditionDefinition { Condition = Condition.Unnoticed });
        Check("Eidolon strike reports explicit resolver cancellation", await Class("eidolon-strike").ExecuteWithResultAsync(arena.Actor, arena.Target) == ActionExecutionResult.Disrupted);
        Check("Cancelled eidolon strike preserves the shared cost", arena.Actor.Actions.TotalActionsRemaining == 2);
    }

    private async Task CheckBomb(string mode)
    {
        using var arena = new Arena(PrologueCast.BuildFriend());
        var bombs = new BombActions(new BattleEventEmitter(arena.Runner));
        string id = BombActions.IdFor(AlchemicalItems.AcidFlaskLesser());
        int count = arena.Actor.Equipment.Consumables.GetCount(AlchemicalItems.AcidFlaskLesserId);
        if (mode == "rejected") arena.Actor.Actions.TryConsumeActions(3);
        if (mode == "disrupted") FlatCheck(arena.Actor);
        arena.Runtime.Random.EnqueueD20(1);
        var result = await bombs.ExecuteThrow(arena.Actor, id, arena.Target);
        var expected = mode == "rejected" ? ActionExecutionResult.Rejected : mode == "disrupted" ? ActionExecutionResult.Disrupted : ActionExecutionResult.Completed;
        Check($"Bomb {mode} returns explicit status", result == expected);
        Check($"Bomb {mode} presents only completed throws", arena.Events.Count(e => e.Type == BattleEventType.AttackRolled) == (mode == "miss" ? 1 : 0));
        Check($"Bomb {mode} preserves inventory semantics", arena.Actor.Equipment.Consumables.GetCount(AlchemicalItems.AcidFlaskLesserId) == count - (mode == "miss" ? 1 : 0));
    }

    private static ClassAction Class(string id) => new(ClassActions.All.Single(s => s.Id == id));

    private async Task CheckCentralizedFeatCommands()
    {
        var wizardBuild = new FreeplayBuild { HeroId = "fenwick",
            Picks = new() { new FreeplayPick(1, FreeplayOptions.Class, "reach-spell") } };
        using (var arena = new Arena(PresetCharacters.BuildFreeplay(wizardBuild, 3)))
        {
            var spell = new SpellCastAction
            {
                SpellId = "range-probe", ActionName = "Range probe", ActionCostCount = 2,
                RequiresTarget = true, TargetMode = TargetMode.Enemies, Area = new AreaDefinition { RangeInFeet = 30 },
                Spell = new SpellDefinition { SpellLevel = 0, DefenseType = SpellDefenseType.None },
            };
            arena.Actor.Spellcasting.Cantrips.Add(spell);
            arena.Grid.MoveCreature(arena.Target, new PF2eVec(8, 1));
            var executor = new PlayerActionExecutor(arena.Runner, arena.Grid, _ => spell);
            Check("Unmodified spell excludes targets beyond its range", !executor.GetSpellTargets(arena.Actor, spell.SpellId, -1).Tiles.Contains(arena.Target.GridPosition));
            Check("Core Reach Spell executes through the host catalog", await executor.ExecuteSelfSkill(arena.Actor, "reach-spell") == ActionExecutionResult.Completed);
            Check("Reach Spell badge uses Core state", AbilityBadges.For(arena.Actor, "reach-spell") == "Ready");
            Check("Core range queries extend the host target list", executor.GetSpellTargets(arena.Actor, spell.SpellId, -1).Tiles.Contains(arena.Target.GridPosition));
            Check("Host casts an extended spell through Core", await executor.ExecuteCast(arena.Actor, spell.SpellId, -1, arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Cast consumes Reach without mutating the prepared spell", AbilityBadges.For(arena.Actor, "reach-spell") == ""
                && spell.Area.RangeInFeet == 30 && spell.RuntimeRangeOverride == null);
        }
        var barbarianBuild = new FreeplayBuild { HeroId = "arkus",
            Picks = new() { new FreeplayPick(8, FreeplayOptions.Class, "renewed-vigor") } };
        Check("Renewed Vigor has Remaster level-eight eligibility", RosterFeats.MinimumLevel("renewed-vigor") == 8
            && FreeplayOptions.Find("renewed-vigor").Level == 8
            && !RosterFeats.Has(PresetCharacters.BuildFreeplay(barbarianBuild, 4), "renewed-vigor"));
        using (var arena = new Arena(PresetCharacters.BuildFreeplay(barbarianBuild, 8)))
        {
            var executor = new PlayerActionExecutor(arena.Runner, arena.Grid, _ => null);
            ClassAction.EnterRage(arena.Actor);
            arena.Actor.Health.ClearTempHP();
            arena.Actor.Combat.MarkAttackActionUsed();
            Check("Authored Rage shares Core lifetime state", arena.Actor.Combat.Rage.IsActive);
            Check("Renewed Vigor's Rage trait permits its concentrate action", ClassAction.Restriction(arena.Actor, new RenewedVigorAction()) == null);
            Check("Core Renewed Vigor executes through the host catalog", await executor.ExecuteSelfSkill(arena.Actor, "renewed-vigor") == ActionExecutionResult.Completed);
            Check("Host Renewed Vigor uses Core's attack-sensitive amount", arena.Actor.Health.TempHP == new RenewedVigorAction().GetTemporaryHitPoints(arena.Actor));
            WayfarerFeature.State(arena.Actor).Raging = false;
            Check("Ending authored Rage expires Renewed Vigor HP", arena.Actor.Health.TempHP == 0 && !arena.Actor.Combat.Rage.IsActive);
        }
    }
    private static PF2eCharacter Wayfarer(string id) => PresetCharacters.BuildWayfarer(BulwarkWayfarers.Find(id)!, 1);
    private static ConditionDefinition FlatCheck(ICharacter actor)
    {
        var definition = new ConditionDefinition { Condition = Condition.Frightened, DisplayName = "Action check", ActionFlatCheckDC = 5 };
        actor.Conditions.AddCondition(definition);
        return definition;
    }

    private static ConditionDefinition BlockConcentrate(ICharacter actor)
    {
        var definition = new ConditionDefinition
        {
            Condition = Condition.Fascinated, DisplayName = "Concentrate blocked",
            ActionRestrictions = new()
            {
                new ActionRestrictionData
                {
                    Type = ActionRestrictionData.RestrictionType.BlockByTrait,
                    BlockedTraits = new TraitRequirement
                    {
                        Type = TraitRequirement.RequirementType.MustHaveAny,
                        RequiredTraits = new() { new TraitDefinition { TraitId = TraitIds.Concentrate } },
                    },
                },
            },
        };
        actor.Conditions.AddCondition(definition);
        return definition;
    }

    private sealed class Arena : IDisposable
    {
        public BattleGrid Grid { get; } = BattleGrid.CreateFlat(12, 8);
        public PF2eCharacter Actor { get; }
        public PF2eCharacter Target { get; } = PrologueCast.BuildPlayer(teamId: 2);
        public BattleRunner Runner { get; }
        public List<BattleEvent> Events { get; } = new();

        /// <summary>The encounter's runtime. It stays entered for the check until disposal.</summary>
        public EncounterRuntime Runtime => scope.Runtime;
        private readonly EngineEncounterScope scope;
        private readonly IDisposable entered;

        public Arena(PF2eCharacter actor)
        {
            Actor = actor;
            scope = new EngineEncounterScope(Grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
            entered = scope.Runtime.Enter();
            Runner = new BattleRunner(scope.Runtime);
            Grid.PlaceCreature(Actor, new PF2eVec(1, 1));
            Grid.PlaceCreature(Target, new PF2eVec(2, 1));
            scope.Registry.Register(Actor);
            scope.Registry.Register(Target);
            Runner.SetPresenter(e => { Events.Add(e); return Task.CompletedTask; });
            Actor.Actions.RefillActions();
        }

        public void Dispose()
        {
            entered.Dispose();
            scope.Dispose();
        }
    }
}
