using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.CompilerServices;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.Spellcasting.Counteract;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Rules;

/// <summary>The champion's devotion spells. <see cref="ClassAction"/> has paid their cost.</summary>
internal static class ChampionActions
{
    /// <summary>The champion's aura: a 15-foot emanation.</summary>
    internal const int AuraTiles = 3;
    private const string Spirits = "shields-of-the-spirit";

    internal static readonly string[] Devotions = ["lay-on-hands", Spirits];

    internal static CharacterFeature Devotion(string id) => new()
    {
        FeatureId = id, DisplayName = id == Spirits ? "Shields of the Spirit" : "Lay on Hands", Category = FeatureCategory.ClassFeature, LevelRequirement = 1,
        Description = ClassActions.Create(id).Description, GrantedActions = [ClassActions.Create(id)],
    };

    private static int Rank(ICharacter actor) => (actor.StatProvider.Level + 1) / 2;

    internal static bool InAura(ICharacter champion, ICharacter ally)
        => AreaCalculator.GetPF2eDistance(champion.GridPosition, champion.TileWidth, ally.GridPosition, ally.TileWidth) <= AuraTiles;

    /// <summary>A living ally, or an undead enemy.</summary>
    internal static bool CanTouch(ICharacter actor, ICharacter target)
        => target.TeamId == actor.TeamId ? CreatureLifeRules.IsLiving(target) : !CreatureLifeRules.IsLiving(target);

    internal static async Task<ActionExecutionResult> LayOnHands(EncounterRuntime runtime, ICharacter actor, ICharacter target, BaseAction action, CounteractTarget? affliction = null)
    {
        int rank = Rank(actor);
        if (target.TeamId == actor.TeamId)
        {
            target.Health.Heal(6 * rank);
            if (target != actor) SpellEffects.Apply(Armor(2), target, actor, rank);
            if (affliction != null) Counteract.Attempt(actor, rank, affliction, sourceName: "Mercy");
            return ActionExecutionResult.Completed;
        }
        int rolled = runtime.Random.Roll(new DiceFormula(rank, 6, 0)).Total;
        var degree = await FeatureSaveResolver.ResolveAsync(actor, target, SavingThrow.Fortitude, StatsCalculator.CalculateSpellDC(actor), action,
            incomingDamageType: DamageType.Vitality);
        if (degree <= DegreeOfSuccess.Failure) SpellEffects.Apply(Armor(-2), target, actor, rank);
        int dealt = BasicSave(rolled, degree);
        if (dealt > 0)
            await runtime.Reactions.DeliverDamage(actor, target, new DamageResult { TotalDamage = dealt, DamageType = DamageType.Vitality, DamageLabel = action.ActionName,
                Source = actor, Cause = DamageCause.Spell, SavingThrowType = SavingThrow.Fortitude });
        return ActionExecutionResult.Completed;
    }

    internal static int BasicSave(int damage, DegreeOfSuccess degree) => degree switch
    {
        DegreeOfSuccess.CriticalSuccess => 0, DegreeOfSuccess.Success => damage / 2, DegreeOfSuccess.CriticalFailure => damage * 2, _ => damage,
    };

    private static SpellEffectDefinition Armor(int value) => new()
    {
        Id = "lay-on-hands", Name = "Lay on Hands", Harmful = value < 0, Duration = SpellEffectDuration.UntilCasterTurnStart,
        Grants = { new ModifierGrant(StatType.AC, ModifierType.Status, value) },
    };

    internal static bool CanShield(ICharacter actor)
        => actor.Equipment?.EquippedShield != null && (actor.Equipment.IsShieldRaised || actor.Equipment.CanRaiseShield());

    /// <summary>Raise the shield. While it stays raised, each ally in the aura is guarded, whenever it enters.</summary>
    /// <param name="companion">The ally Security shields for a minute, wherever it goes.</param>
    internal static void ShieldsOfTheSpirit(EncounterRuntime runtime, ICharacter actor, ICharacter? companion = null)
    {
        if (!actor.Equipment.IsShieldRaised) actor.Equipment.RaiseShield(actor);
        int rank = Rank(actor);
        foreach (var ally in runtime.World.Registry.All.Where(c => c != actor && c.TeamId == actor.TeamId && c.Health?.IsDead == false).ToArray())
            SpellEffects.Apply(new SpellEffectDefinition
            {
                Id = Spirits, Name = "Shields of the Spirit", Duration = SpellEffectDuration.UntilCasterTurnStart,
                Grants =
                {
                    new ModifierGrant(StatType.AC, ModifierType.Status, 1, (effect, _) => Guards(effect)),
                    new CallbackGrant("Spirit damage to attackers", Watch, Unwatch, 1 + (rank - 1) / 2),
                },
            }, ally, actor, rank);
        if (companion != null) ShieldCompanion(runtime, actor, companion, rank);
    }

    private const string Companion = "companion-shield";

    /// <summary>The allies Security can shield: the living ones in the aura.</summary>
    internal static List<ICharacter> Shieldable(ICharacter actor) => CombatantQuery.RegistryOf(actor)?.All
        .Where(c => c != actor && c.TeamId == actor.TeamId && c.Health?.IsAlive == true && InAura(actor, c)).ToList() ?? [];

    private static void ShieldCompanion(EncounterRuntime runtime, ICharacter actor, ICharacter companion, int rank)
    {
        foreach (var old in runtime.World.Registry.All.SelectMany(c => SpellEffects.On(c)).Where(e => e.Definition.Id == Companion && e.Caster == actor).ToArray())
            SpellEffects.End(old);
        SpellEffects.Apply(new SpellEffectDefinition
        {
            Id = Companion, Name = "Security", Duration = SpellEffectDuration.Minutes, DurationValue = 1,
            Grants =
            {
                new ModifierGrant(StatType.AC, ModifierType.Status, 1),
                new CallbackGrant("Spirit damage to attackers", Watch, Unwatch, 1 + (rank - 1) / 2),
            },
        }, companion, actor, rank);
    }

    /// <summary>The spirit shield of the aura yields to the companion shield, so an attacker takes the damage once.</summary>
    private static bool Guards(SpellEffectInstance effect)
        => effect.Definition.Id == Companion || !SpellEffects.Has(effect.Owner, Companion) && effect.Caster.Equipment?.IsShieldRaised == true && effect.Caster.Health?.IsAlive == true && InAura(effect.Caster, effect.Owner);

    private static readonly ConditionalWeakTable<SpellEffectInstance, Thorns> Watchers = new();

    private static void Watch(SpellEffectInstance effect, int dice)
    {
        var thorns = new Thorns(effect, dice);
        Watchers.AddOrUpdate(effect, thorns);
        effect.Owner.RuleEvents.Subscribe<AttackResolvedContext>(thorns, RuleEventPriority.Late);
    }

    private static void Unwatch(SpellEffectInstance effect, int dice)
    {
        if (Watchers.TryGetValue(effect, out var thorns)) effect.Owner.RuleEvents.Unsubscribe<AttackResolvedContext>(thorns);
    }

    private sealed class Thorns(SpellEffectInstance effect, int dice) : IRuleEventHandler<AttackResolvedContext>
    {
        public void HandleEvent(AttackResolvedContext ctx)
        {
            var attacker = ctx.Attacker;
            if (ctx.Target != effect.Owner || attacker == null || attacker.TeamId == effect.Owner.TeamId || attacker.Health?.IsAlive != true || !Guards(effect)) return;
            if (EncounterRuntime.Of(effect.Owner) is not { } runtime) return;
            int damage = runtime.Random.Roll(new DiceFormula(dice, 4, 0)).Total;
            runtime.Start(() => runtime.Reactions.DeliverDamage(effect.Caster, attacker, new DamageResult { TotalDamage = damage, DamageType = DamageType.Spirit,
                DamageLabel = effect.Definition.Name, Source = effect.Caster, Cause = DamageCause.Spell }));
        }
    }
}
