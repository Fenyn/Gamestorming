using System.Collections.Generic;
using System.Linq;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Presets;

namespace Ungilded.Rules;

/// <summary>The champion's blessing: swiftness, shield or armament.</summary>
public static class ChampionBlessings
{
    public const string Swiftness = "blessing-swiftness", Shield = "blessing-shield", Fearsome = "blessing-fearsome",
        GhostTouch = "blessing-ghost-touch", Vitalizing = "blessing-vitalizing";

    public static readonly IReadOnlyList<string> Ids = [Swiftness, Shield, Fearsome, GhostTouch, Vitalizing];

    public static CharacterFeature Create(string id) => id switch
    {
        Swiftness => Named(new CharacterFeature(), id, "Blessed Swiftness",
            "+5 feet status to Speed. Allies in your 15-foot aura gain +2 status to AC and saves against reactions to their movement."),
        Shield => Named(new CharacterFeature(), id, "Blessed Shield",
            "Your shield gains Hardness and Hit Points as if it had a reinforcing rune for your level."),
        Fearsome => Named(new BlessedArmament(id), id, "Blessed Armament: Fearsome",
            "Your main weapon has a fearsome rune: a critical hit makes the foe frightened 1. Critical hits also add the weapon's critical specialization effect."),
        GhostTouch => Named(new BlessedArmament(id), id, "Blessed Armament: Ghost Touch",
            "Your main weapon has a ghost touch rune, which harms incorporeal foes in full. Critical hits also add the weapon's critical specialization effect."),
        _ => Named(new BlessedArmament(id), id, "Blessed Armament: Vitalizing",
            "Your main weapon has a vitalizing rune: a hit deals 1d6 persistent vitality damage to undead, and a critical hit makes them enfeebled 1 until the end of your next turn. Critical hits also add the weapon's critical specialization effect."),
    };

    private static CharacterFeature Named(CharacterFeature feature, string id, string name, string description)
    {
        feature.FeatureId = id; feature.DisplayName = name; feature.Description = description;
        feature.Category = FeatureCategory.ClassFeature; feature.LevelRequirement = 3;
        return feature;
    }

    internal static bool IsSwift(ICharacter c) => RosterFeats.Has(c, Swiftness);

    /// <summary>True when <paramref name="mover"/> starts its move in the aura of an ally with Blessed Swiftness.</summary>
    internal static bool GuardsMovement(ICharacter mover) => CombatantQuery.TargetsInRange(CombatantQuery.RegistryOf(mover), mover, ChampionActions.AuraTiles, enemies: false)
        .Any(ally => ally != mover && ally.Health.IsAlive && IsSwift(ally));

    /// <summary>The reinforcing rune of the champion's level: minor from 3, lesser from 7, moderate from 10.</summary>
    internal static void ReinforceShield(ICharacter c)
    {
        if (c.Equipment?.EquippedShield is not { } shield) return;
        if (!RosterFeats.Has(c, Shield)) { shield.Reinforce(0, 0, 0, 0); return; }
        switch (c.StatProvider.Level)
        {
            case >= 10: shield.Reinforce(3, 13, 64, 104); break;
            case >= 7: shield.Reinforce(3, 10, 52, 80); break;
            default: shield.Reinforce(3, 8, 44, 64); break;
        }
    }

    /// <summary>One property rune on the main weapon, and its critical specialization.</summary>
    private sealed class BlessedArmament(string rune) : CharacterFeature, IGhostTouchFeature
    {
        private readonly CriticalSpecializationFeature _specialization = new((owner, _, weapon) => IsBlessed(owner, weapon)) { DisplayName = "Blessed Armament" };
        private Rune? _handler;

        private static bool IsBlessed(ICharacter owner, WeaponInstance? weapon) => weapon != null && weapon == owner.Equipment?.MainHandWeapon;

        public bool GivesGhostTouch(ICharacter owner, WeaponInstance weapon) => rune == GhostTouch && IsBlessed(owner, weapon);

        public override void OnGranted(ICharacter character, RuleEventBus bus)
        {
            if (_handler != null || bus == null) return;
            _specialization.OnGranted(character, bus);
            bus.Subscribe(_handler = new Rune(character, rune), RuleEventPriority.Normal);
        }

        public override void OnRevoked(ICharacter character, RuleEventBus bus)
        {
            if (_handler == null) return;
            _specialization.OnRevoked(character, bus);
            bus?.Unsubscribe(_handler);
            _handler = null;
        }

        private sealed class Rune(ICharacter owner, string rune) : IRuleEventHandler<OnHitContext>
        {
            public void HandleEvent(OnHitContext hit)
            {
                if (hit.Attacker != owner || !IsBlessed(owner, hit.Weapon) || hit.Target?.Conditions == null) return;
                bool critical = hit.Degree == DegreeOfSuccess.CriticalSuccess;
                if (rune == Fearsome && critical && hit.Target.DefenseProfile?.IsConditionTraitImmune(Fear) != true)
                    hit.Target.Conditions.AddCondition(ConditionDatabase.Instance.Frightened, 1, source: owner);
                if (rune != Vitalizing || !CreatureLifeRules.HasTrait(hit.Target, "undead")) return;
                hit.Target.Conditions.ApplyPersistentDamage(new DiceFormula(1, 6, 0), DamageType.Vitality, owner);
                if (critical) hit.Target.Conditions.AddCondition(ConditionDatabase.Instance.Enfeebled, 1, duration: 1, source: owner);
            }

            private static readonly TraitCollection Fear = new(new[]
                { new TraitDefinition { TraitId = "emotion" }, new TraitDefinition { TraitId = "fear" }, new TraitDefinition { TraitId = "mental" } });
        }
    }
}
