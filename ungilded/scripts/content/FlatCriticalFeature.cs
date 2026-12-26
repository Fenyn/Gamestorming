using System.Collections.Generic;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;

namespace Ungilded.Content;

/// <summary>House rule: the owner's critical Strikes deal a set amount of damage instead of a doubled
/// roll. The result carries no dice, so the roll panel and the log show the number alone.</summary>
public sealed class FlatCriticalFeature : SubscribedFeature<DamageRollContext>
{
    public int Damage { get; }

    public FlatCriticalFeature(int damage)
    {
        Damage = damage;
        FeatureId = "flat-critical"; DisplayName = "Flat Critical"; Category = FeatureCategory.CreatureAbility;
        Description = $"A critical hit deals {damage} damage.";
    }

    private sealed class Handler(ICharacter owner, int damage) : IRuleEventHandler<DamageRollContext>
    {
        public void HandleEvent(DamageRollContext ctx)
        {
            if (ctx.Attacker != owner || !ctx.IsCritical || ctx.CreatureStrikeIndex == null) return;
            ctx.BaseDamage.Formula = new DiceFormula(0, 0, damage);
            ctx.BaseDamage.DiceRolls = new List<int>();
            ctx.BaseDamage.TotalDamage = damage;
        }
    }

    protected override int SubscriptionPriority => RuleEventPriority.Early;
    protected override IRuleEventHandler<DamageRollContext> CreateHandler(ICharacter character) => new Handler(character, Damage);
}
