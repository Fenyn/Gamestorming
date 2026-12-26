using System.Collections.Generic;
using PF2e.Core;
using PF2e.Data;

namespace Ungilded.Freeplay;

/// <summary>The size each hero has from their ancestry. No heritage in the roster changes it.</summary>
public static class FreeplaySize
{
    private static readonly HashSet<string> Small = new() { "Goblin", "Halfling", "Gnome", "Fungus Leshy" };

    public static CreatureSize Of(string heroId)
        => FreeplaySight.Ancestry(heroId) is { } ancestry && Small.Contains(ancestry) ? CreatureSize.Small : CreatureSize.Medium;

    /// <summary>Set a hero's size. A Medium hero keeps the default.</summary>
    public static void Apply(PF2eCharacter hero, string heroId)
    {
        if (Of(heroId) is var size && size == CreatureSize.Medium) return;
        hero.Stats.SizeOverride = size;
        hero.InvalidateSizeCache();
    }
}
