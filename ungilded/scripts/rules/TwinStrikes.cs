using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>Two Strikes against one foe that deal their damage together when both hit.</summary>
internal static class TwinStrikes
{
    internal static async Task<ActionExecutionResult> Resolve(ICharacter actor, ICharacter target, WeaponInstance firstWeapon, WeaponInstance secondWeapon, BaseAction action)
    {
        StrikeContext? first = null, second = null;
        var result = await Strike(actor, target, firstWeapon, action, hit => first = hit);
        if (result != ActionExecutionResult.Completed) return result;
        if (first?.DamageResult?.TotalDamage >= target.Health.CurrentHP + target.Health.TempHP) { await Deliver(first); return result; }
        if (target.Health.IsAlive && FlankingRules.CanAttack(actor) && ReachRules.IsWithinReach(actor, target, WeaponRangeRules.RangeTiles(actor, secondWeapon)))
            result = await Strike(actor, target, secondWeapon, action, hit => second = hit);
        if (first != null && second != null)
            await StrikeResolver.DeliverSuppressedStrikeDamage(Combine(first, second, action), first, second);
        else if ((first ?? second) is { } alone) await Deliver(alone);
        return result;
    }

    internal static DamageResult Combine(StrikeContext first, StrikeContext second, BaseAction action)
        => DoubleSliceAction.CombineDamage(first.DamageResult, second.DamageResult, action.ActionName);

    internal static Task Deliver(StrikeContext hit) => StrikeResolver.DeliverSuppressedStrikeDamage(hit.DamageResult, hit);

    /// <summary>A Strike whose damage waits for <see cref="Deliver"/>.</summary>
    internal static Task<ActionExecutionResult> Strike(ICharacter actor, ICharacter target, WeaponInstance? weapon, BaseAction action, System.Action<StrikeContext> onHit)
        => StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor, target, action, weaponOverride: weapon, suppressDamageDelivery: true, onHit: onHit, onComplete: done));
}
