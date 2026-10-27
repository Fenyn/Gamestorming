using System.Threading.Tasks;
using PF2e.Core;
using PF2e.Data;

namespace Ungilded.Combat;

internal static class SpellOutcomePresentation
{
    internal static async Task EmitAsync(BattleEventEmitter events, ICharacter caster, SpellContext? resolved)
    {
        if (resolved?.TargetResults == null) return;

        foreach (var tr in resolved.TargetResults)
        {
            var target = tr.Target;
            if (target == null) continue;

            if (tr.DamageResult != null && tr.DamageResult.TotalDamage > 0)
            {
                await events.EmitDamage(caster, target, tr.DamageResult.TotalDamage,
                    type: tr.DamageResult.DamageType,
                    degree: tr.IsSecondaryDamage ? null : tr.Degree,
                    description: tr.IsSecondaryDamage
                        ? $"{target.Name} takes {tr.DamageResult.TotalDamage} {tr.DamageResult.DamageType} {tr.DamageResult.DamageLabel?.ToLowerInvariant() ?? "secondary"} damage"
                        : $"{target.Name} takes {tr.DamageResult.TotalDamage} {tr.DamageResult.DamageType} ({tr.Degree})",
                    result: tr.DamageResult);
            }

            if (tr.HealingApplied > 0)
            {
                await events.Emit(new BattleEvent
                {
                    Type = BattleEventType.Healed,
                    Source = caster,
                    Target = target,
                    IntValue = tr.HealingApplied,
                    Description = $"{target.Name} heals {tr.HealingApplied} HP"
                });
            }
        }
    }

}
