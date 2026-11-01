using System.Collections.Generic;
using System.Linq;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public static class FreeplayReadiness
{
    // Match the feat picker's original-slot prerequisites and permanent unlocks.
    public static int UnassignedChoices(FreeplayBuild build, int level, HashSet<string> unlocked)
        => ActionableSlots(build, level, unlocked).Count;

    public static IReadOnlyList<FreeplaySlot> ActionableSlots(FreeplayBuild build, int level, HashSet<string> unlocked)
    {
        var slots = FreeplayOptions.Slots(build.HeroId, level, build.Instinct).ToArray();
        var missing = new List<FreeplaySlot>();
        for (int index = 0; index < slots.Length; index++)
        {
            var slot = slots[index];
            if (build.Picks.Any(pick => pick.Level == slot.Level && pick.Slot == slot.Kind)) continue;
            var earlier = slots.Take(index).ToHashSet();
            var candidate = build.Copy();
            candidate.Picks = candidate.Picks.Where(pick => earlier.Contains(new(pick.Level, pick.Slot))).ToList();
            if (!FreeplayOptions.HasCandidates(candidate, slot, unlocked)) continue;
            var character = PresetCharacters.BuildFreeplay(candidate, slot.Level);
            if (FreeplayOptions.Eligible(candidate, slot, character, unlocked).Count > 0) missing.Add(slot);
        }
        return missing;
    }
}
