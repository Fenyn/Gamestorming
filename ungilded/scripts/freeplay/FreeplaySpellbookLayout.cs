using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public enum FreeplaySpellSlotState { Assigned, Unavailable, Locked }

public sealed record FreeplaySpellSlot(int Index, FreeplaySpellSlotState State, int? UnlockLevel = null);

public sealed record FreeplaySpellRank(int Rank, int AssignedCount, int CurrentPositionCount,
    IReadOnlyList<FreeplaySpellSlot> Slots)
{
    public bool IsAvailable => AssignedCount > 0;
}

/// <summary>Display positions only. Assignment rights remain with FreeplaySpellbook.</summary>
public static class FreeplaySpellbookLayout
{
    public static IReadOnlyList<FreeplaySpellRank> Ranks(PF2eCharacter hero, int maximumLevel)
    {
        var ranks = new List<FreeplaySpellRank>();
        var casting = hero.Spellcasting;
        var wayfarer = BulwarkWayfarers.Find(FreeplayRoster.ClassId(hero.Id));
        for (int rank = 0; rank <= 9; rank++)
        {
            int assigned = FreeplaySpellbook.Assigned(hero, rank).Count;
            int capacity = Math.Max(assigned, casting?.GetMaxSlots(rank) ?? 0);
            var slots = Enumerable.Range(0, capacity).Select(index => new FreeplaySpellSlot(index,
                index < assigned ? FreeplaySpellSlotState.Assigned : FreeplaySpellSlotState.Unavailable)).ToList();
            if (casting != null && rank > 0)
            {
                int BaseCapacity(int level) => casting.Sources.Select((source, index) =>
                    index == 0 && wayfarer != null && source.ProgressionFormula == SpellProgressionFormula.Explicit
                        ? WayfarerCasting.Slots(wayfarer.IntendedClass, level)[rank]
                        : source.GetSpellSlots(level, rank)).Sum();

                int currentBase = BaseCapacity(hero.Stats.Level);
                for (int level = hero.Stats.Level + 1; level <= maximumLevel; level++)
                {
                    int futureBase = BaseCapacity(level);
                    int futureSchool = casting.SchoolSlotSchool != null && futureBase > 0 ? 1 : 0;
                    // Retain current modifiers, including any blend trades, while projecting the
                    // existing source progression. Future feat choices grant no display positions.
                    int futureCapacity = casting.GetMaxSlots(rank) + futureBase - currentBase
                        + futureSchool - casting.GetSchoolBonusSlots(rank);
                    while (slots.Count < futureCapacity)
                        slots.Add(new(slots.Count, FreeplaySpellSlotState.Locked, level));
                }
            }
            ranks.Add(new(rank, assigned, capacity, slots));
        }
        return ranks;
    }
}
