using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e.Core;

namespace Ungilded.Combat;

public sealed partial class CombatSession
{
    private async Task<IReadOnlyList<ICharacter>> ChooseCreatureSubset(CreatureSubsetChoice choice)
    {
        if (!IsPlayerControlled(choice.Actor) || _autoReactions.Contains(choice.Actor) || ReactionPromptHandler == null)
            return choice.Suggested;
        var runtime = Runtime!;
        return await CreatureSubsetPicker.ChooseAsync(choice,
            (title, labels) => ChooseFromList(choice.Actor, null, title, labels), runtime.ThrowIfCancellationRequested);
    }
}
