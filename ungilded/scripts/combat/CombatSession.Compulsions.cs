using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Spellcasting.Compulsion;

namespace Ungilded.Combat;

/// <summary>Behold the Weave on a player character: between turns, the player commits the actions
/// its next turn must attempt. Without an answer the spell's own commitment stands.</summary>
public sealed partial class CombatSession
{
    private readonly HashSet<CompulsionEntry> _commitsAsked = new();

    private async Task ChooseCommitmentsAsync()
    {
        if (ReactionPromptHandler == null) return;
        foreach (var hero in _team1.Where(c => IsPlayerControlled(c) && !_removed.Contains(c)).ToList())
        {
            int required = CompulsionRules.RequiredCommitment(hero);
            var entry = CompulsionRules.Of(hero).FirstOrDefault(e => e.Kind == CompulsionKind.Commit && e.Phase == CompulsionPhase.Waiting);
            if (required <= 0 || entry == null || !_commitsAsked.Add(entry)) continue;

            var options = CommitOptions(hero);
            var steps = new List<CompelledStep>();
            int left = required;
            while (left > 0)
            {
                string purpose = $"{entry.Name ?? "Commit"} · {left} {(left == 1 ? "action" : "actions")} left";
                int index = await ChooseFromList(hero, entry.Source, purpose, options.Select(o => o.Label).ToList());
                if (index < 0) break;
                steps.Add(options[index].Step.Copy());
                left -= System.Math.Max(1, options[index].Step.Cost);
            }
            if (left <= 0) CompulsionRules.Commit(hero, steps);
        }
    }

    /// <summary>What a hero can commit to: Strike, Stride, Raise a Shield and each spell it can cast.</summary>
    private static List<(string Label, CompelledStep Step)> CommitOptions(ICharacter hero)
    {
        var options = new List<(string, CompelledStep)>
        {
            ("Strike", new CompelledStep { Kind = CompelledStepKind.Strike }),
            ("Stride", new CompelledStep { Kind = CompelledStepKind.Move }),
        };
        if (hero.Equipment?.EquippedShield != null)
            options.Add(("Raise a Shield", new CompelledStep { Kind = CompelledStepKind.Action, ActionId = ActionIdentity.Of(new RaiseShieldAction()) }));
        var casting = hero.Spellcasting;
        if (casting == null) return options;
        foreach (var spell in casting.GetUniqueCantrips().Concat(casting.GetCastableLeveledSpells()).OfType<SpellCastAction>())
        {
            if (spell.IsReaction || spell.ActionCostCount <= 0) continue;
            int cost = spell.ActionCostCount;
            options.Add(($"{spell.ActionName}, {cost} {(cost == 1 ? "action" : "actions")}",
                new CompelledStep { Kind = CompelledStepKind.Action, ActionId = ActionIdentity.Of(spell), Action = spell, Cost = cost }));
        }
        return options;
    }
}
