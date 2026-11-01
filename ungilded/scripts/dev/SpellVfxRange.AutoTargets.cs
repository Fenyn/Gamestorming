using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using Ungilded.Combat;
using Vec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class SpellVfxRange
{
    // All candidates come from the host's combat targeting queries. This chooses a demonstration,
    // not a second implementation of spell range, heightening, line of effect, or area geometry.
    private async Task<ActionExecutionResult> CastAtAutoTargets(SpellCastAction spell, int variant)
    {
        var session = _combat!.Session!;
        var caster = _casters[0];
        var executor = session.PlayerActions;
        var plan = executor.GetSpellTargets(caster, spell.SpellId, variant);
        bool support = !spell.Spell.IsDamaging && (spell.Spell.IsHealing
            || SelfCasts.Contains(spell.SpellId) || AllyCasts.Contains(spell.SpellId));
        var enemies = session.Team2.Cast<ICharacter>().ToArray();
        var allies = _casters.Cast<ICharacter>().ToArray();
        var preferred = support ? allies : enemies;
        var others = support ? enemies : allies;
        var candidates = preferred.Concat(others)
            .Where(c => plan.Tiles.Contains(c.GridPosition)).ToArray();
        if (plan.Kind is TargetingKind.SingleEnemy or TargetingKind.SingleAlly or TargetingKind.SingleAny)
        {
            using var entered = session.Runtime!.Enter();
            var variants = PF2e.Spellcasting.SpellVariantRules.Available(spell, caster);
            var execution = spell.CreateExecution(variant >= 0 ? variants[variant] : null);
            candidates = candidates.Where(c => execution.CanPerform(caster, c)).ToArray();
        }
        switch (plan.Kind)
        {
            case TargetingKind.SelfArea:
                AutoAim.Text = "Target: caster / emanation";
                return await executor.ExecuteCast(caster, spell.SpellId, variant, null);
            case TargetingKind.AreaAim:
                if (plan.Tiles.Count == 0) break;
                var aim = plan.Tiles.OrderByDescending(tile =>
                {
                    var covered = executor.GetAreaTemplateTiles(caster, spell.SpellId, tile, variant);
                    return preferred.Count(c => covered.Contains(c.GridPosition)) * 10
                        - others.Count(c => covered.Contains(c.GridPosition));
                }).ThenBy(tile => Distance(tile, preferred[0].GridPosition))
                    .ThenBy(tile => tile.x).ThenBy(tile => tile.y).First();
                AutoAim.Text = $"Area aim: {aim.x}, {aim.y}";
                return await executor.ExecuteCast(caster, spell.SpellId, variant, aim);
            case TargetingKind.SquaresAim:
                var squares = new List<Vec>();
                while (squares.Count < plan.SquareCount)
                {
                    var next = plan.Tiles.Where(tile => !squares.Contains(tile)
                        && (squares.Count == 0 || squares.Any(p => Distance(p, tile) == 1)))
                        .OrderBy(tile => Distance(tile, preferred[0].GridPosition))
                        .ThenBy(tile => tile.x).ThenBy(tile => tile.y).ToArray();
                    if (next.Length == 0) break;
                    squares.Add(next[0]);
                }
                if (squares.Count != plan.SquareCount) break;
                AutoAim.Text = $"Target: {squares.Count} connected squares";
                return await executor.ExecuteCastSquares(caster, spell.SpellId, variant, squares);
            case TargetingKind.MultiEnemy:
            case TargetingKind.MultiAlly:
            case TargetingKind.MultiAny:
                var targets = candidates.Take(plan.MaxTargets).ToList();
                // Forbidding Ward's second selection names the enemy the ward protects against.
                if (spell.SpellId == "forbidding-ward")
                    targets = allies.Where(c => plan.Tiles.Contains(c.GridPosition)).Take(1)
                        .Concat(enemies.Where(c => plan.Tiles.Contains(c.GridPosition)).Take(1)).ToList();
                if (targets.Count == 0) break;
                AutoAim.Text = "Targets: " + string.Join(", ", targets.Select(c => c.Name));
                return await executor.ExecuteCastTargets(caster, spell.SpellId, variant, targets);
            default:
                if (candidates.Length == 0) break;
                AutoAim.Text = "Target: " + candidates[0].Name;
                return await executor.ExecuteCast(caster, spell.SpellId, variant, candidates[0].GridPosition);
        }
        AutoAim.Text = "No legal auto-target in this encounter";
        return ActionExecutionResult.Rejected;
    }

    private static int Distance(Vec a, Vec b) => Math.Abs(a.x - b.x) + Math.Abs(a.y - b.y);
}
