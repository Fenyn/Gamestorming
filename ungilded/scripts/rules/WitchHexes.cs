using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.CompilerServices;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Rules;

/// <summary>The hexes of the witch's Basic Lessons: what the player names first, and what each does while it is Sustained.</summary>
internal static class WitchHexes
{
    private const int Rounds = 10, ConcentrateDC = 5;

    private static readonly string[] Kinds = ["aberration", "animal", "beast", "celestial", "construct", "dragon", "elemental", "fey", "fiend",
        "fungus", "monitor", "ooze", "plant", "undead"];

    internal static readonly IReadOnlyList<ActionOption> Elements =
        new[] { "fire", "air", "earth", "metal", "water", "wood" }.Select(Named).ToList();

    private static ActionOption Named(string key) => new(key, char.ToUpperInvariant(key[0]) + key[1..]);

    /// <summary>The kinds of creature a Blood Ward can name. The kinds of the foes in the fight come first.</summary>
    internal static IReadOnlyList<ActionOption> WardKinds(ICharacter witch)
    {
        var foes = CombatantQuery.ScanCombatants(CombatantQuery.RegistryOf(witch), witch, enemies: true, foe => foe.Health.IsAlive).ToList();
        return Kinds.OrderByDescending(kind => foes.Count(foe => CreatureLifeRules.HasTrait(foe, kind))).Select(Named).ToList();
    }

    /// <summary>The creatures a Needle of Vengeance can protect: the witch and each ally.</summary>
    internal static IReadOnlyList<ActionOption> Wards(ICharacter witch) => Party(witch).Select(ally => new ActionOption(Key(ally), ally.Name)).ToList();

    internal static string Key(ICharacter creature) => creature.UniqueId.ToString();

    private static IEnumerable<ICharacter> Party(ICharacter witch) => CombatantQuery.ScanCombatants(CombatantQuery.RegistryOf(witch), witch, enemies: false,
        ally => ally.Health.IsAlive).Prepend(witch).Distinct();

    /// <summary>The effect a hex leaves on its target, or null when this result leaves none.</summary>
    internal static SpellEffectDefinition? Effect(string id, string? option, ICharacter witch, ICharacter target, int rank, DegreeOfSuccess degree)
    {
        switch (id)
        {
            case "clinging-ice" when degree <= DegreeOfSuccess.Failure:
                return Hex("clinging-ice", "Clinging Ice", harmful: true,
                    new ModifierGrant(StatType.Speed, ModifierType.Circumstance, degree == DegreeOfSuccess.CriticalFailure ? -10 : -5));
            case "blood-ward" when option != null:
                int bonus = rank >= 5 ? 2 : 1;
                return Hex(id, "Blood Ward", harmful: false,
                    new ModifierGrant(StatType.AC, ModifierType.Status, bonus, (_, attack) => CreatureLifeRules.HasTrait(attack.Attacker, option)),
                    Watch<SavingThrowContext>("Saves against the named kind", (_, save) =>
                    {
                        if (save.SourceHasTrait(option)) save.Modifiers.Add(ModifierType.Status, bonus);
                    }));
            case "veil-of-dreams" when degree <= DegreeOfSuccess.Success:
                var veil = Hex(id, "Veil of Dreams", harmful: true,
                    new ModifierGrant(StatType.Perception, ModifierType.Status, -1), new ModifierGrant(StatType.AttackRoll, ModifierType.Status, -1),
                    new ModifierGrant(StatType.Will, ModifierType.Status, -1),
                    Watch<SavingThrowContext>("Will saves against sleep", (_, save) =>
                    {
                        if (save.SaveType == SavingThrow.Will && save.SourceAction?.Traits?.HasTraitById("sleep") == true) save.Modifiers.Add(ModifierType.Status, -1);
                    }));
                if (degree <= DegreeOfSuccess.Failure)
                    veil.Grants.Add(ActionFlatCheck.Grant("Veil of Dreams", _ => new ActionFlatCheck { Label = "Veil of Dreams", DC = ConcentrateDC, Traits = [TraitIds.Concentrate] }));
                return veil;
            case "needle-of-vengeance" when Party(witch).FirstOrDefault(ally => Key(ally) == option) is { } named:
                return Hex(id, "Needle of Vengeance", harmful: true, new CallbackGrant($"Punishes hostile acts against {named.Name}",
                    (effect, _) => Needles.Add(effect, new Needle(effect, named, rank)),
                    (effect, _) => { if (Needles.TryGetValue(effect, out var needle)) needle.Release(); }));
            case "elemental-betrayal" when option != null:
                int weakness = 2 + (rank - 1) / 2;
                return Hex(id, "Elemental Betrayal", harmful: true, new CallbackGrant($"Weakness {weakness} to {option}",
                    (effect, _) => effect.Owner.DefenseProfile?.AddWeakness(option == "fire" ? new DamageAffinity(DamageType.Fire, weakness)
                        : new DamageAffinity(DamageType.Untyped, weakness) { Kind = option }, effect),
                    (effect, _) => effect.Owner.DefenseProfile?.RemoveAllFromSource(effect)));
            default: return null;
        }
    }

    private static SpellEffectDefinition Hex(string id, string name, bool harmful, params SpellEffectGrant[] grants)
    {
        var hex = new SpellEffectDefinition { Id = id, Name = name, Harmful = harmful, Dismissable = true, Duration = SpellEffectDuration.Sustained, DurationValue = Rounds };
        hex.Grants.AddRange(grants);
        return hex;
    }

    /// <summary>A grant that answers one kind of rule event on the effect's owner while the effect lasts.</summary>
    private static CallbackGrant Watch<T>(string label, Action<SpellEffectInstance, T> answer) where T : class
    {
        var live = new ConditionalWeakTable<SpellEffectInstance, Listener<T>>();
        return new CallbackGrant(label, (effect, _) =>
        {
            var listener = new Listener<T>(context => answer(effect, context));
            live.AddOrUpdate(effect, listener);
            effect.Owner.RuleEvents?.Subscribe(listener, RuleEventPriority.Bonus);
        }, (effect, _) => { if (live.TryGetValue(effect, out var listener)) effect.Owner.RuleEvents?.Unsubscribe(listener); });
    }

    private sealed class Listener<T>(Action<T> answer) : IRuleEventHandler<T> where T : class
    {
        public void HandleEvent(T context) => answer(context);
    }

    private static readonly ConditionalWeakTable<SpellEffectInstance, Needle> Needles = new();

    /// <summary>Hurts the hexed foe once for each hostile action it takes against the named creature: an attack, or an effect with a save.</summary>
    private sealed class Needle : IRuleEventHandler<AttackResolvedContext>, IRuleEventHandler<DegreeAdjustmentContext>
    {
        private readonly SpellEffectInstance _effect;
        private readonly ICharacter _named;
        private readonly int _rank;
        private int _answered = -1;

        internal Needle(SpellEffectInstance effect, ICharacter named, int rank)
        {
            (_effect, _named, _rank) = (effect, named, rank);
            named.RuleEvents?.Subscribe<AttackResolvedContext>(this, RuleEventPriority.Late);
            named.RuleEvents?.Subscribe<DegreeAdjustmentContext>(this, RuleEventPriority.Final);
        }

        internal void Release()
        {
            _named.RuleEvents?.Unsubscribe<AttackResolvedContext>(this);
            _named.RuleEvents?.Unsubscribe<DegreeAdjustmentContext>(this);
        }

        public void HandleEvent(AttackResolvedContext attack)
        {
            if (attack.Attacker == _effect.Owner && attack.Target == _named) Prick();
        }

        public void HandleEvent(DegreeAdjustmentContext roll)
        {
            if (roll.CheckType == DegreeCheckType.SavingThrow && roll.Actor == _named && roll.Reactor == _effect.Owner) Prick();
        }

        private void Prick()
        {
            var foe = _effect.Owner;
            int action = foe.Combat?.ActionSequence ?? 0;
            if (action == _answered || foe.Health?.IsAlive != true || EncounterRuntime.Of(foe) is not { } runtime) return;
            _answered = action;
            runtime.Start(async () =>
            {
                var degree = await FeatureSaveResolver.ResolveAsync(_effect.Caster, foe, SavingThrow.Will, StatsCalculator.CalculateSpellDC(_effect.Caster),
                    _effect.SourceSpell, incomingDamageType: DamageType.Mental);
                int damage = ChampionActions.BasicSave(2 * _rank, degree);
                if (damage > 0)
                    await runtime.Reactions.DeliverDamage(_effect.Caster, foe, new DamageResult { TotalDamage = damage, DamageType = DamageType.Mental,
                        DamageLabel = _effect.Definition.Name, Source = _effect.Caster, Cause = DamageCause.Spell, SavingThrowType = SavingThrow.Will });
            });
        }
    }
}
