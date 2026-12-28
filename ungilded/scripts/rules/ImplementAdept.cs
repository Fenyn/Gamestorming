using System;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.Utilities;
using Ungilded.Presets;

namespace Ungilded.Rules;

/// <summary>Implement Adept (level 7): the stronger benefit of one implement the thaumaturge has.</summary>
internal static class ImplementAdept
{
    internal const string Chalice = "adept-chalice", Amulet = "adept-amulet", Weapon = "adept-weapon";
    internal static readonly string[] Ids = [Chalice, Amulet, Weapon];

    private const int Level = 7, WoundReachTiles = 6;

    internal static CharacterFeature Create(string id)
    {
        var (name, text, implement) = id switch
        {
            Chalice => ("Adept: Chalice", "When you or an ally within 30 feet takes piercing or slashing damage from a foe's critical hit, or persistent bleed damage, the chalice gives that creature more until the end of your next turn. A sip gives temporary HP equal to twice your level. Draining restores 5 HP per level.", ""),
            Amulet => ("Adept: Amulet", "When you use Amulet's Abeyance, choose one damage type of the attack. The creature you protect gains resistance 5 to it until the start of your next turn.", AmuletReaction.Id),
            Weapon => ("Adept: Weapon", "When the Strike of your weapon implement's reaction fails, but not critically, it still deals 1 damage of the weapon's type plus the damage of your Exploit Vulnerability.", WeaponImplement.Id),
            _ => throw new ArgumentOutOfRangeException(nameof(id), id, "No adept benefit."),
        };
        return new AdeptFeature(implement) { FeatureId = id, DisplayName = name, Category = FeatureCategory.ClassFeature, LevelRequirement = Level, Description = text };
    }

    /// <summary>Tells each thaumaturge with the adept chalice about the wounds of <paramref name="hero"/>.</summary>
    internal static IDisposable Watch(ICharacter hero, EncounterRuntime? runtime)
    {
        void Hurt(DamageEvent blow)
        {
            if (!Bleeds(hero, blow.Result)) return;
            foreach (var healer in runtime?.World.Registry.All.Where(c => c.TeamId == hero.TeamId && RosterFeats.Has(c, Chalice)
                && ReachRules.IsWithinReach(c, hero, WoundReachTiles)).ToArray() ?? [])
            {
                var state = WayfarerFeature.State(healer);
                state.Wounded[hero] = state.Turns + 1;
            }
        }
        if (hero.Health is not { } health) return new Release(() => { });
        health.OnDamageTaken += Hurt; health.OnDamageAbsorbed += Hurt;
        return new Release(() => { health.OnDamageTaken -= Hurt; health.OnDamageAbsorbed -= Hurt; });
    }

    private static bool Bleeds(ICharacter hero, DamageResult blow)
    {
        bool Took(DamageType type) => blow.DamageAfterDefenses is { } pools ? pools.TryGetValue(type, out int amount) && amount > 0 : blow.DamageType == type;
        if (blow.Cause == DamageCause.Persistent) return Took(DamageType.Bleed);
        return blow.Cause == DamageCause.Strike && blow.WasCritical && blow.Source != null && blow.Source.TeamId != hero.TeamId
            && (Took(DamageType.Piercing) || Took(DamageType.Slashing));
    }

    /// <summary>Whether the adept chalice gives <paramref name="drinker"/> its greater restoration.</summary>
    internal static bool IsWounded(ICharacter healer, ICharacter drinker)
        => WayfarerFeature.State(healer) is var state && state.Wounded.TryGetValue(drinker, out int until) && state.Turns <= until;

    private sealed class Release(Action dispose) : IDisposable { public void Dispose() => dispose(); }
}

/// <summary>One adept benefit. The weapon's works here, the others in the implement they improve.</summary>
public sealed class AdeptFeature(string implement) : SubscribedFeature<AttackResolvedContext>
{
    public override System.Collections.Generic.IEnumerable<string> AdditionalPrerequisiteLabels => implement == "" ? [] : [Label];
    protected override string? AdditionalCharacterPrerequisiteError(ICharacter character)
        => implement == "" || RosterFeats.Has(character, implement) ? null : "Requires " + Label;
    private string Label => implement == WeaponImplement.Id ? "Implement: Weapon" : "Implement: Amulet";

    protected override int SubscriptionPriority => RuleEventPriority.Final;
    protected override IRuleEventHandler<AttackResolvedContext> CreateHandler(ICharacter character) => new Handler(character, FeatureId == ImplementAdept.Weapon);

    private sealed class Handler(ICharacter owner, bool weapon) : IRuleEventHandler<AttackResolvedContext>
    {
        public void HandleEvent(AttackResolvedContext attack)
        {
            if (!weapon || attack.Attacker != owner || attack.Degree != DegreeOfSuccess.Failure || attack.SourceAction is not { IsReaction: true }
                || attack.Strike?.Weapon?.WeaponDef is not { } held || WayfarerFeature.State(owner).Prey != attack.Target || EncounterRuntime.Of(owner) is not { } runtime) return;
            int damage = 1 + ThaumaturgeActions.Weakness(owner, attack.Target, [held.DamageType]);
            runtime.Start(() => runtime.Reactions.DeliverDamage(owner, attack.Target, new DamageResult { TotalDamage = damage, DamageType = held.DamageType,
                DamageLabel = "Implement's Interruption", Source = owner, Cause = DamageCause.Feature }));
        }
    }
}
