using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;

namespace Ungilded.Combat;

internal sealed partial class SkillActions
{
    private async Task PresentFeatActivity(FeatActionBase activity)
    {
        foreach (var outcome in activity.ActivityEvents)
        {
            if (outcome.Strike is { } strike) await _events.EmitStrike(strike.Attacker, strike.Defender, strike);
            else if (outcome.Spell is { } spell)
            {
                if (!outcome.IsSpellContinuation) await _events.Emit(new BattleEvent { Type = BattleEventType.SpellCast, Source = spell.Caster,
                    Target = spell.Targets.Count > 0 ? spell.Targets[0] : null,
                    Description = $"{spell.Caster.Name} casts {spell.SourceAction.ActionName}" });
                await SpellOutcomePresentation.EmitAsync(_events, spell.Caster, spell);
            }
            else if (outcome.Mover is { } mover && outcome.Path is { Count: > 1 } path)
            {
                await _events.Emit(new BattleEvent { Type = BattleEventType.MovementStarted, Source = mover });
                for (int i = 1; i < path.Count; i++) await _events.Emit(new BattleEvent { Type = BattleEventType.MovementStep,
                    Source = mover, Path = new() { path[i - 1], path[i] } });
                await _events.Emit(new BattleEvent { Type = BattleEventType.MovementCompleted, Source = mover });
            }
        }
    }
}
