using System.Collections.Generic;
using PF2e.Data;

namespace Ungilded.Data;

/// <summary>Changes the pack's colour wording for creatures whose art uses other colours.</summary>
public static class CreatureDescriptions
{
    private static readonly Dictionary<string, (string Pack, string Host)> Colours = new()
    {
        ["hobgoblin-soldier"] = ("gray, ashen skin", "orange skin"),
        ["xulgath-warrior"] = ("dull gray, dark gray, or ashen scales", "plum or gray scales"),
    };

    public static void MatchArt(EnemyDefinition creature, string slug)
    {
        if (Colours.TryGetValue(slug, out var text) && creature.Description != null)
            creature.Description = creature.Description.Replace(text.Pack, text.Host);
    }
}
