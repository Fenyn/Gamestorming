using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Reactions;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>The justice cause's champion reaction: guard an ally in the aura, then Strike the foe in reach.</summary>
public sealed class JusticeReaction : EncounterBoundFeature, IDamageReaction
{
    public JusticeReaction()
    {
        FeatureId="retributive-strike"; DisplayName="Retributive Strike"; Category=FeatureCategory.ClassFeature;
        Description="Reaction when a foe within 15 feet damages an ally within 15 feet: the ally resists 2 + your level. You then Strike the foe if it is in your reach.";
    }
    public bool CanProtectAlly => true;
    public int ProtectReachTiles => ChampionActions.AuraTiles;
    public int ReactionPriority => 5;
    public bool CanReact(ICharacter reactor,ICharacter source,DamageResult damage) =>
        reactor.Health.IsAlive && reactor.Actions.ReactionAvailable && reactor.Conditions?.AreReactionsBlocked()!=true &&
        source!=null && source.TeamId!=reactor.TeamId && ReachRules.IsWithinReach(reactor,source,ChampionActions.AuraTiles);
    public bool ShouldAIUse(ICharacter reactor,ICharacter source,DamageResult damage) => true;
    public ReactionPromptInfo GetPromptInfo(ICharacter reactor,DamageResult damage) => new()
    { Title="Retributive Strike",Description=$"Prevent up to {2+reactor.StatProvider.Level} damage to your ally; retaliate if the attacker is in reach." };

    /// <summary>Relentless Reaction (level 9): a Strike that hits also deals persistent spirit damage equal to the Charisma modifier.</summary>
    private static void Burn(ICharacter reactor,ICharacter foe)
    {
        int charisma=(reactor.Stats.Charisma-10)/2;
        if (charisma>0 && Presets.RosterFeats.Has(reactor,Relentless) && foe.Health?.IsAlive==true)
            foe.Conditions?.ApplyPersistentDamage(new DiceFormula(0,0,charisma),DamageType.Spirit,reactor);
    }

    internal const string Relentless="relentless-reaction";
    public void Execute(ICharacter reactor,ICharacter source,DamageResult damage)
    {
        if (!reactor.Actions.TryConsumeReaction()) return;
        DamageCut.Resist(damage,2+reactor.StatProvider.Level);
        if (ReachRules.IsWithinReach(reactor,source,WeaponAttackCalculator.ResolveWeapon(reactor).GetRangeInTiles()))
            Owner(reactor).Lifetime.Track(StrikeResolver.ExecuteStrike(reactor,source,new StrikeAction(),actionName:"Retributive Strike",mapOverride:0,suppressMapAccrual:true,onHit:strike=>Burn(reactor,source)));
    }
}
