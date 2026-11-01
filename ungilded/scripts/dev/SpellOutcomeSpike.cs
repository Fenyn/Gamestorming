using System;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Rules;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Classes;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.RuleEvents;
using PF2e.Spellcasting;
using PF2e.Utilities;

namespace Ungilded.Dev;

/// <summary>Host spell outcomes preserve commitment boundaries, Core subclass effects and class damage bonuses.</summary>
public partial class SpellOutcomeSpike : SpikeBase
{
    /// <summary>The spike's encounter runtime; every check runs inside it.</summary>
    private EncounterRuntime _runtime = null!;

    protected override async Task RunSpikeAsync(DataManager data)
    {
        var grid = BattleGrid.CreateFlat(5, 5);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        _runtime = scope.Runtime;
        await CheckClericSpells(grid);
        await CheckDomainSpells(grid);
        await CheckClericLevelTwo(grid);
        await CheckClericDamageBatch(grid);
        await CheckClericChannelBatch(grid);
        await CheckClericInfusionBatch(grid);
        await CheckClericMartialBatch(grid);
        await CheckClericRestorativeBatch(grid);
        await CheckClericAlliedSaveBatch(grid);
        await CheckClericSharedBatch(grid);
        await CheckClericFontBatch(grid);
        await CheckHostOutcomes(grid);
        await CheckPotencyBonus();
        await CheckPotencyConsumedRank();
        await CheckNestedPsycheCasts();
        await CheckCasterPresetsKeepCoreSpells(grid);
        await CheckDirectFeatCantrip();
        await CheckHexRider();
        CheckRankProjection();
    }

    private async Task CheckHostOutcomes(BattleGrid grid)
    {
        var caster = Caster();
        grid.PlaceCreature(caster, new PF2e.Vector2Int(1, 1));
        var definition = Definition();
        caster.Spellcasting.LeveledSpells.Add(definition);
        var runner = new BattleRunner();
        var spells = new SpellActions(grid, new BattleEventEmitter(runner), _ => definition);
        runner.SetPresenter(evt =>
        {
            if (evt.Type == BattleEventType.SpellCast) caster.Spellcasting.LeveledSpells.Clear();
            return Task.CompletedTask;
        });
        var rejected = await spells.ExecuteCast(caster, definition.SpellId, -1, caster.GridPosition);
        Check("preparation lost during presentation rejects before spending", rejected == ActionExecutionResult.Rejected
            && caster.Actions.TotalActionsRemaining == 3);

        runner.SetPresenter(_ => Task.CompletedTask);
        caster.Spellcasting.LeveledSpells.Add(definition);
        var castCheck = new ConditionDefinition
        {
            Condition = Condition.Frightened, DisplayName = "Cast check", ActionFlatCheckDC = 5,
        };
        caster.Conditions.AddCondition(castCheck);
        _runtime.Random.EnqueueD20(1);
        var disrupted = await spells.ExecuteCast(caster, definition.SpellId, -1, caster.GridPosition);
        Check("host returns condition disruption", disrupted == ActionExecutionResult.Disrupted);
        Check("condition disruption pays actions but retains preparation", caster.Actions.TotalActionsRemaining == 2
            && caster.Spellcasting.LeveledSpells.Contains(definition));
        caster.Conditions.RemoveCondition(castCheck);
        var completed = await spells.ExecuteCast(caster, definition.SpellId, -1, caster.GridPosition);
        Check("host returns completion after resolution", completed == ActionExecutionResult.Completed
            && caster.Actions.TotalActionsRemaining == 1 && caster.Spellcasting.LeveledSpells.Count == 0);
        Check("earlier call results remain independent", rejected == ActionExecutionResult.Rejected
            && disrupted == ActionExecutionResult.Disrupted);
        Check("host leaves shared spell state clear", definition.ActiveVariant == null && definition.RuntimeRangeOverride == null);
    }

    private async Task CheckPotencyBonus()
    {
        var caster = Caster();
        var definition = Definition();
        definition.Spell.DamageFormula = new DiceFormula(1, 4, 0);
        caster.Spellcasting.LeveledSpells.Add(definition);
        var potency = new PF2e.RuleEvents.Features.SorcerousPotencyFeature();
        potency.OnGranted(caster, caster.RuleEvents);
        var execution = definition.CreateExecution();
        SpellContext? context = null;
        void Capture(SpellCompletionEvent evt) { if (ReferenceEquals(evt.Context.SourceAction, execution)) context = evt.Context; }
        SpellCastAction.OnSpellResolved += Capture;
        ActionExecutionResult result;
        try { result = await execution.ExecuteAreaWithResultAsync(caster, new AreaTargetResult()); }
        finally { SpellCastAction.OnSpellResolved -= Capture; potency.OnRevoked(caster, caster.RuleEvents); }
        Check("execution reports completion and pays its canonical preparation", result == ActionExecutionResult.Completed
            && caster.Spellcasting.LeveledSpells.Count == 0 && caster.Actions.TotalActionsRemaining == 2);
        Check("execution result path preserves the potency bonus", context?.SharedDamageFormula?.Modifier == 1);
        Check("execution restores its shared definition", definition.Spell.DamageFormula.Modifier == 0
            && ReferenceEquals(execution.Spell, definition.Spell) && execution.ActiveVariant == null);
    }

    private async Task CheckHexRider()
    {
        var caster = Caster();
        var target = Caster();
        var spec = ClassActions.All.First(s => s.Id == "clinging-ice");
        var hex = ClassMagic.Build(spec, caster)!;
        int speed = StatsCalculator.GetEffectiveSpeed(target);
        _runtime.Random.EnqueueD20(1);
        var result = await hex.ExecuteWithResultAsync(caster, target);
        Check("HexSpell advertises explicit outcomes", hex.SupportsExplicitExecutionResults);
        Check("HexSpell completes through the typed pipeline", result == ActionExecutionResult.Completed);
        Check("HexSpell retains its speed rider", StatsCalculator.GetEffectiveSpeed(target) < speed);
    }

    private async Task CheckDirectFeatCantrip()
    {
        var caster = Caster();
        var target = Caster();
        target.TeamId = 2;
        var definition = Ungilded.Data.UtilityCantrips.Get("feat-caustic-blast");
        caster.Spellcasting.Cantrips.Add(definition);
        var execution = definition.CreateExecution();
        _runtime.Random.EnqueueD20(1);
        var result = await execution.ExecuteAreaWithResultAsync(caster, new AreaTargetResult
        {
            AffectedCharacters = new() { target },
        });
        Check("feat cantrip supplies an isolated typed execution", definition.SupportsIsolatedExecution
            && definition.SupportsExplicitExecutionResults && !ReferenceEquals(execution, definition));
        Check("direct feat cantrip retains its critical failure rider", result == ActionExecutionResult.Completed
            && target.Conditions.HasCondition(Condition.PersistentDamage));
        Check("direct feat cantrip spends its own action cost", caster.Actions.TotalActionsRemaining == 1);
    }

    private static SpellCastAction Definition() => new()
    {
        ActionName = "Outcome spell", SpellId = "outcome-spell", ActionCostCount = 1,
        Traits = new TraitCollection(), TargetMode = TargetMode.Allies,
        Spell = new SpellDefinition { SpellLevel = 1 },
    };

    private static PF2eCharacter Caster()
    {
        var modifiers = new ModifierStack();
        var stats = new PF2eCharacterStats(modifiers)
        {
            Level = 1, Constitution = 10, Intelligence = 16, BaseSpeedInFeet = 25,
            CharacterClass = new ClassDefinition { ClassName = "Wizard", HitPointsPerLevel = 6 },
        };
        var actor = new PF2eCharacter
        {
            Name = "Caster", TeamId = 1, Stats = stats, StatProvider = stats, Modifiers = modifiers,
            Actions = new ActionResource(), Combat = new CombatState(), RuleEvents = new RuleEventBus(),
        };
        actor.Conditions = new ConditionTracker(actor, actor.Actions, modifiers);
        actor.Health = new Health(actor, usesDying: false);
        actor.Health.Initialize();
        actor.Health.OverrideMaxHP(100);
        actor.Actions.RefillActions();
        actor.Spellcasting = new PF2e.CharacterComponents.Spellcasting(actor, stats);
        actor.Spellcasting.Sources.Add(new SpellcastingSource { CastingType = SpellcastingType.Prepared });
        return actor;
    }
}
