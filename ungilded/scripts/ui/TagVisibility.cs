using System;
using System.Collections.Generic;

namespace Ungilded.UI;

/// <summary>Class traits remain in rules metadata and do not appear as display pills.</summary>
public static class TagVisibility
{
    private static readonly HashSet<string> ClassTraits = new(StringComparer.OrdinalIgnoreCase)
    {
        "Alchemist", "Animist", "Barbarian", "Bard", "Champion", "Cleric", "Commander", "Druid",
        "Exemplar", "Fighter", "Guardian", "Gunslinger", "Inventor", "Investigator", "Kineticist",
        "Magus", "Monk", "Oracle", "Psychic", "Ranger", "Rogue", "Sorcerer", "Summoner",
        "Swashbuckler", "Thaumaturge", "Witch", "Wizard",
    };

    public static bool IsVisible(string tag) => !ClassTraits.Contains(tag.Trim());
}
