using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Presets;

namespace Ungilded.Rules;

/// <summary>Flurry of Blows. <see cref="ClassAction"/> has paid its cost.</summary>
internal static class MonkActions
{
    /// <summary>Two unarmed Strikes. The second may take another foe; two hits on one foe deal their damage together.</summary>
    internal static async Task<ActionExecutionResult> Flurry(EncounterRuntime runtime, ICharacter actor, ICharacter target, BaseAction action)
    {
        actor.Combat.MarkFlourishUsed();
        StrikeContext? first = null, second = null;
        var result = await Strike(actor, target, action, hit => first = hit);
        if (result != ActionExecutionResult.Completed) return result;
        var next = target;
        bool lands = first != null && first.DamageResult?.TotalDamage >= target.Health.CurrentHP + target.Health.TempHP;
        if (lands) { await Deliver(first!); first = null; }
        if (actor.Health.IsAlive && FlankingRules.CanAttack(actor))
        {
            int reach = WeaponAttackCalculator.ResolveWeapon(actor).GetRangeInTiles();
            var foes = CombatantQuery.ScanCombatants(runtime.World.Registry, actor, enemies: true, foe => foe.Health.IsAlive && ReachRules.IsWithinReach(actor, foe, reach))
                .OrderByDescending(foe => foe == target).ToList();
            if (foes.Count > 1) next = await runtime.Choices.RequestTarget(actor, foes) ?? foes[0];
            else next = foes.FirstOrDefault();
            if (next != target && first != null) { await Deliver(first); first = null; }
            if (next != null) result = await Strike(actor, next, action, hit => second = hit);
        }
        if (first != null && second != null)
            await StrikeResolver.DeliverSuppressedStrikeDamage(TwinStrikes.Combine(first, second, action), first, second);
        else if ((first ?? second) is { } alone) await Deliver(alone);
        if (next == target && target.Health.IsAlive && (Dealt(first) || Dealt(second)) && RosterFeats.Has(actor, "stunning-blows"))
            await StunningBlows.Resolve(runtime, actor, target, action);
        return result;
    }

    private static bool Dealt(StrikeContext? hit) => hit?.DamageResult?.TotalDamage > 0;

    private static Task Deliver(StrikeContext hit) => TwinStrikes.Deliver(hit);

    private static Task<ActionExecutionResult> Strike(ICharacter actor, ICharacter target, BaseAction action, System.Action<StrikeContext> onHit)
        => TwinStrikes.Strike(actor, target, null, action, onHit);
}
