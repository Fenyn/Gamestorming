using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using PF2e.RuleEvents.Reactions;
using PF2e.Spellcasting.Effects;

namespace Ungilded.Rules;

/// <summary>The amulet implement: resist the exploited foe's damage to you or an ally within 15 feet.</summary>
public sealed class AmuletReaction : EncounterBoundFeature, IAsyncDamageReaction
{
    public const string Id = "implement-amulet";

    public AmuletReaction()
    {
        FeatureId = Id; DisplayName = "Implement: Amulet"; Category = FeatureCategory.ClassFeature; LevelRequirement = 5;
        Description = "Reaction when the target of your Exploit Vulnerability would damage you or an ally within 15 feet: resistance to that damage equal to 2 + your level.";
    }

    public bool CanProtectAlly => true;
    public bool ProtectsSelfToo => true;
    public int ProtectReachTiles => ChampionActions.AuraTiles;
    public int ReactionPriority => 5;

    public bool CanReact(ICharacter reactor, ICharacter source, DamageResult damage)
        => reactor.Health?.IsAlive == true && reactor.Actions?.ReactionAvailable == true && reactor.Conditions?.AreReactionsBlocked() != true
            && damage?.TotalDamage > 0 && source != null && WayfarerFeature.State(reactor).Prey == source;

    public bool ShouldAIUse(ICharacter reactor, ICharacter source, DamageResult damage) => true;

    public ReactionPromptInfo GetPromptInfo(ICharacter reactor, DamageResult damage)
        => new() { Title = "Amulet's Abeyance", Description = $"Resist up to {Resistance(reactor)} of the damage." };

    private const int LingeringResistance = 5;

    private static int Resistance(ICharacter reactor) => 2 + reactor.StatProvider.Level;

    public void Execute(ICharacter reactor, ICharacter source, DamageResult damage) => Owner(reactor).Lifetime.Track(ExecuteAsync(reactor, source, damage));

    public async Task ExecuteAsync(ICharacter reactor, ICharacter source, DamageResult damage)
    {
        if (!reactor.Actions.TryConsumeReaction()) return;
        DamageCut.Resist(damage, Resistance(reactor));
        if (!Presets.RosterFeats.Has(reactor, ImplementAdept.Amulet) || damage.PendingTarget is not { } guarded) return;
        var types = damage.TypedDamageBreakdown?.Where(part => part.Value > 0).Select(part => part.Key.ToString()).ToList();
        if (types is not { Count: > 0 }) types = [damage.DamageType.ToString()];
        string type = (types.Count == 1 ? null : await Owner(reactor).Choices.RequestOption(reactor, "Amulet's Abeyance", types)) ?? types[0];
        SpellEffects.Apply(new SpellEffectDefinition
        {
            Id = "amulets-abeyance", Name = "Amulet's Abeyance", Duration = SpellEffectDuration.UntilCasterTurnStart,
            Grants = { new ResistanceGrant(Enum.Parse<DamageType>(type), LingeringResistance) },
        }, guarded, reactor);
    }
}

/// <summary>The weapon implement: Strike the exploited foe when it concentrates, manipulates or moves in reach.</summary>
public static class WeaponImplement
{
    public const string Id = "implement-weapon";

    public static CharacterFeature Create() => new Reaction
    {
        FeatureId = Id, DisplayName = "Implement: Weapon", Category = FeatureCategory.ClassFeature, LevelRequirement = 5,
        Description = "Reaction when the target of your Exploit Vulnerability uses a concentrate, manipulate or move action in your reach: Strike it. A critical hit disrupts the action. Critical hits with your weapon add its critical specialization effect.",
        OnConcentrate = true, Allows = (reactor, foe) => WayfarerFeature.State(reactor).Prey == foe,
    };

    private sealed class Reaction : ReactiveStrikeFeature
    {
        private readonly CriticalSpecializationFeature _critical = new((_, _, weapon) => weapon.WeaponDef.Category != WeaponCategory.Unarmed)
            { FeatureId = "critical-specialization", DisplayName = "Implement: Weapon", Category = FeatureCategory.ClassFeature };

        public override void OnGranted(ICharacter character, RuleEventBus bus) { base.OnGranted(character, bus); _critical.OnGranted(character, bus); }
        public override void OnRevoked(ICharacter character, RuleEventBus bus) { _critical.OnRevoked(character, bus); base.OnRevoked(character, bus); }
    }
}

/// <summary>Resistance to all damage against one damage instance.</summary>
internal static class DamageCut
{
    /// <summary>It applies to each damage type on its own. The creature's own resistance counts when it is higher.</summary>
    internal static void Resist(DamageResult damage, int resistance) => damage.InstanceResistance = Math.Max(damage.InstanceResistance, resistance);
}
