using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Core;

namespace Ungilded.Combat;

internal static class CreatureSubsetPicker
{
    internal static async Task<IReadOnlyList<ICharacter>> ChooseAsync(CreatureSubsetChoice choice,
        Func<string, IReadOnlyList<string>, Task<int>> prompt, Action checkCancellation)
    {
        var remaining = choice.Candidates.Distinct().ToList(); var selected = new List<ICharacter>();
        while (remaining.Count > 0 && selected.Count < choice.Limit)
        {
            var labels = new[] { "Done" }.Concat(remaining.Select(target => target.Name)).ToArray();
            int index = await prompt($"{choice.Purpose} · Exclude {selected.Count}/{choice.Limit}", labels);
            checkCancellation();
            if (index < 0) return null!;
            if (index == 0) break;
            selected.Add(remaining[index - 1]); remaining.RemoveAt(index - 1);
        }
        return selected;
    }
}
