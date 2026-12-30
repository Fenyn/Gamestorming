using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Data;

/// <summary>How the armor on the player's own hero looks. Two armors are equal when they look the same.</summary>
/// <param name="Look">The drawing, or empty when the outfit shows.</param>
/// <param name="Material">Empty for the colors of the drawing.</param>
public sealed record OwnHeroArmor(string Look, string Material)
{
    public static readonly OwnHeroArmor None = new("", "");

    /// <summary>The colors of the material, by first slot.</summary>
    public Godot.Collections.Dictionary? Colors { get; init; }

    public bool Equals(OwnHeroArmor? other) => other != null && (Look, Material) == (other.Look, other.Material);
    public override int GetHashCode() => (Look, Material).GetHashCode();
}

/// <summary>The look of each armor, from assets/sprites/heroes/own/armors.json. tools/art/own_hero/armor_table.py writes it.</summary>
public sealed class OwnHeroArmors(Godot.Collections.Dictionary table)
{
    private readonly Dictionary<string, OwnHeroArmor> _armors = Rows(table, "armors"), _categories = Rows(table, "categories");

    /// <summary>The look of an armor, else of the one it is made from, else the usual one of its category.</summary>
    public OwnHeroArmor Of(string armor, string baseArmor, string category)
        => _armors.GetValueOrDefault(armor) ?? _armors.GetValueOrDefault(baseArmor) ?? (armor.Length == 0 ? null : _categories.GetValueOrDefault(category)) ?? OwnHeroArmor.None;

    private static Dictionary<string, OwnHeroArmor> Rows(Godot.Collections.Dictionary table, string part)
    {
        var materials = table["materials"].AsGodotDictionary();
        return table[part].AsGodotDictionary().ToDictionary(pair => pair.Key.AsString(), pair =>
        {
            string[] row = pair.Value.AsGodotArray().Select(word => word.AsString()).ToArray();
            string material = row.ElementAtOrDefault(1) ?? "";
            return new OwnHeroArmor(row[0], material) { Colors = material.Length == 0 ? null : materials[material].AsGodotDictionary() };
        });
    }
}
