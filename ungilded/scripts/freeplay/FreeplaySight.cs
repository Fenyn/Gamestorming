using System.Collections.Generic;
using PF2e.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>The sight each Freeplay hero has from their ancestry or heritage. <see cref="FreeplaySize"/> gives the size, and nothing else of the ancestry is given.</summary>
public static class FreeplaySight
{
    /// <summary>The founders' ancestries come from the Bulwark character roster; <see cref="WayfarerSpec"/> holds the others.</summary>
    private static readonly Dictionary<string, string> Founders = new()
    {
        ["player"] = "Human", ["tharr"] = "Dwarf", ["elara"] = "Elf", ["fenwick"] = "Halfling", [OwnHero.Id] = "Human",
    };

    private static readonly Dictionary<string, VisionType> Sights = new()
    {
        ["Human"] = VisionType.Normal, ["Halfling"] = VisionType.Normal,
        ["Elf"] = VisionType.LowLight, ["Gnome"] = VisionType.LowLight, ["Snakefolk"] = VisionType.LowLight,
        ["Dwarf"] = VisionType.Darkvision, ["Goblin"] = VisionType.Darkvision, ["Orc"] = VisionType.Darkvision,
        // Leshies have low-light vision; the fungus heritage gives darkvision.
        ["Fungus Leshy"] = VisionType.Darkvision,
    };

    public static string? Ancestry(string heroId) => BulwarkWayfarers.Find(heroId)?.Ancestry ?? Founders.GetValueOrDefault(heroId);

    public static VisionType Of(string heroId)
        => Ancestry(heroId) is { } ancestry ? Sights.GetValueOrDefault(ancestry, VisionType.Normal) : VisionType.Normal;
}
