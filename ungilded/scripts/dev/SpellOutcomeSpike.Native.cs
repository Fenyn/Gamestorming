using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.Rules;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;
using PF2e.Utilities;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckPotencyConsumedRank()
    {
        var caster = Caster();
        caster.Spellcasting.Sources.Clear();
        var source = new SpellcastingSource
        {
            CastingType = SpellcastingType.Spontaneous,
            ProgressionFormula = SpellProgressionFormula.Explicit,
        };
        source.ExplicitSlotsByRank[10] = 1;
        caster.Spellcasting.Sources.Add(source);
        caster.Spellcasting.InitializeSlots();
        var definition = Definition();
        definition.Spell.Identity = new SpellIdentity { SpellName = "Potency healing" };
        definition.Spell.IsDivineFontSpell = true;
        definition.Spell.DamageFormula = new DiceFormula(1, 4, 2);
        definition.Spell.HealingFormula = new DiceFormula(1, 8, 3);
        var hands = new HealingHandsFeature(definition.Spell.Identity);
        hands.OnGranted(caster, caster.RuleEvents);
        var potency = new SorcerousPotencyFeature();
        potency.OnGranted(caster, caster.RuleEvents);
        SpellContext? context = null;
        void Capture(SpellCompletionEvent evt) { if (evt.Caster == caster) context = evt.Context; }
        SpellCastAction.OnSpellResolved += Capture;
        ActionExecutionResult result;
        try { result = await definition.ExecuteAreaWithResultAsync(caster, new AreaTargetResult()); }
        finally
        {
            SpellCastAction.OnSpellResolved -= Capture;
            hands.OnRevoked(caster, caster.RuleEvents);
            potency.OnRevoked(caster, caster.RuleEvents);
        }
        Check("Sorcerer bonus uses the consumed rank ten slot", result == ActionExecutionResult.Completed
            && context?.ConsumedSlotLevel == 10 && context.CastLevel == 10
            && context.SharedDamageFormula.Modifier == 12 && caster.Spellcasting.GetCurrentSlots(10) == 0);
        Check("Sorcerer healing bonus composes with Healing Hands", context?.SharedHealingFormula is { DieSize: 10, Modifier: 13 });
        Check("plain cast retains definition metadata", ReferenceEquals(context?.Spell, definition.Spell)
            && context?.Spell.IsDivineFontSpell == true && ReferenceEquals(context.Spell.Identity, definition.Spell.Identity)
            && caster.Combat.CastDivineFontThisTurn);
        Check("potency leaves source formulas untouched", definition.Spell.DamageFormula.Modifier == 2
            && definition.Spell.HealingFormula is { DieSize: 8, Modifier: 3 });
    }

    private async Task CheckNestedPsycheCasts()
    {
        var outer = Caster();
        var inner = Caster();
        outer.Stats.Level = 3;
        inner.Stats.Level = 5;
        WayfarerFeature.State(outer).PsycheTurns = 2;
        var psyches = new[] { (outer, new UnleashPsycheFeature()), (inner, new UnleashPsycheFeature()) };
        foreach (var (actor, feature) in psyches) feature.OnGranted(actor, actor.RuleEvents);
        var definition = Definition();
        definition.Spell.SpellLevel = 0;
        definition.Spell.DamageFormula = new DiceFormula(1, 4, 0);
        definition.Spell.HealingFormula = new DiceFormula(1, 8, 1);
        outer.Spellcasting.Cantrips.Add(definition);
        inner.Spellcasting.Cantrips.Add(definition);
        var contexts = new Dictionary<ICharacter, SpellContext>();
        Task<ActionExecutionResult>? nested = null;
        void CastNested(ICharacter caster)
        {
            if (ReferenceEquals(caster, outer))
                nested = definition.ExecuteAreaWithResultAsync(inner, new AreaTargetResult());
        }
        void Capture(SpellCompletionEvent evt)
        {
            if (evt.Caster == outer || evt.Caster == inner) contexts[evt.Caster] = evt.Context;
        }
        SpellCastAction.OnSpellCasted += CastNested;
        SpellCastAction.OnSpellResolved += Capture;
        ActionExecutionResult result;
        try
        {
            result = await definition.ExecuteAreaWithResultAsync(outer, new AreaTargetResult());
            Check("nested cast completes independently", nested != null
                && await nested == ActionExecutionResult.Completed && result == ActionExecutionResult.Completed);
        }
        finally
        {
            SpellCastAction.OnSpellCasted -= CastNested;
            SpellCastAction.OnSpellResolved -= Capture;
        }
        Check("nested casts produce both contexts", contexts.ContainsKey(outer) && contexts.ContainsKey(inner));
        if (contexts.TryGetValue(outer, out var outerContext) && contexts.TryGetValue(inner, out var innerContext))
        {
            Check("nested Psychic bonus belongs to its caster", outerContext.SharedDamageFormula.Modifier == 4
                && innerContext.SharedDamageFormula.Modifier == 0);
            Check("Psychic bonus leaves healing unchanged", outerContext.SharedHealingFormula.Modifier == 1
                && innerContext.SharedHealingFormula.Modifier == 1);
            Check("nested casts have separate actions and formulas", !ReferenceEquals(outerContext.SourceAction, innerContext.SourceAction)
                && !ReferenceEquals(outerContext.SourceAction, definition)
                && !ReferenceEquals(outerContext.SharedDamageFormula, innerContext.SharedDamageFormula));
            Check("nested casts spend only their own actions", outer.Actions.TotalActionsRemaining == 2
                && inner.Actions.TotalActionsRemaining == 2 && definition.Spell.DamageFormula.Modifier == 0);
        }

        WayfarerFeature.State(outer).PsycheTurns = 0;
        outer.Actions.RefillActions();
        contexts.Clear();
        SpellCastAction.OnSpellResolved += Capture;
        try { result = await definition.ExecuteAreaWithResultAsync(outer, new AreaTargetResult()); }
        finally
        {
            SpellCastAction.OnSpellResolved -= Capture;
            foreach (var (actor, feature) in psyches) feature.OnRevoked(actor, actor.RuleEvents);
        }
        Check("a cast after the psyche subsides gets no Psychic bonus", result == ActionExecutionResult.Completed
            && contexts.TryGetValue(outer, out var later) && later.SharedDamageFormula.Modifier == 0);
    }

    /// <summary>Sorcerer and Psychic presets keep Core spell subclasses, and their class bonuses still reach those spells.</summary>
    private async Task CheckCasterPresetsKeepCoreSpells(BattleGrid grid)
    {
        int subclassed = 0;
        bool allMatch = true;
        foreach (var entry in FreeplayRoster.All.Where(h => h.Class is "Sorcerer" or "Psychic"))
        {
            var hero = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = entry.Id, Weapon = entry.Weapon }, 5);
            foreach (var spell in hero.Spellcasting.Cantrips.Concat(hero.Spellcasting.LeveledSpells).Where(s => !s.Spell.IsFocusSpell))
            {
                if (!SpellCatalog.TryCreate(WayfarerCasting.BaseId(spell), out var core)) continue;
                allMatch &= spell.GetType() == core.GetType();
                if (core.GetType() != typeof(SpellCastAction)) subclassed++;
            }
            if (entry.Class == "Psychic")
                Check($"{entry.Name} has the Unleash Psyche damage feature",
                    hero.Features.ActiveFeatures.OfType<UnleashPsycheFeature>().Any());
        }
        Check("Sorcerer and Psychic presets keep each Core spell's action subclass", allMatch && subclassed > 0);

        Check("three-action Force Barrage with Sorcerous Potency deals three shards plus one", await BarrageDamage(grid, new SorcerousPotencyFeature(), 0) == 7);
        Check("three-action Force Barrage with an unleashed psyche deals three shards plus two", await BarrageDamage(grid, new UnleashPsycheFeature(), 2) == 8);
        Check("three-action Force Barrage after the psyche subsides deals three shards only", await BarrageDamage(grid, new UnleashPsycheFeature(), 0) == 6);
    }

    private async Task<int> BarrageDamage(BattleGrid grid, CharacterFeature feature, int psycheTurns)
    {
        var caster = Caster();
        var foe = Caster();
        foe.TeamId = 2;
        grid.PlaceCreature(caster, new(0, 3));
        grid.PlaceCreature(foe, new(0, 4));
        _runtime.World.Registry.Register(caster);
        _runtime.World.Registry.Register(foe);
        WayfarerFeature.State(caster).PsycheTurns = psycheTurns;
        feature.OnGranted(caster, caster.RuleEvents);
        var barrage = SpellCatalog.Create("force-barrage");
        caster.Spellcasting.LeveledSpells.Add(barrage);
        try
        {
            var execution = barrage.CreateExecution(barrage.Spell.CostVariants.Single(v => v.ActionCost == 3));
            _runtime.Random.EnqueueDie(Enumerable.Repeat(1, 12).ToArray());
            var result = await execution.ExecuteWithResultAsync(caster, foe);
            return result == ActionExecutionResult.Completed ? foe.Health.MaxHP - foe.Health.CurrentHP : -1;
        }
        finally
        {
            feature.OnRevoked(caster, caster.RuleEvents);
            WayfarerFeature.State(caster).PsycheTurns = 0;
            _runtime.Random.ClearAllOverrides();
            foreach (var actor in new[] { caster, foe }) { grid.RemoveCreature(actor); _runtime.World.Registry.Unregister(actor); }
        }
    }
}
