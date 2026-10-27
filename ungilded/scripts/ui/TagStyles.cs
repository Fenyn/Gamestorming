using System;
using System.Collections.Generic;

namespace Ungilded.UI;

/// <summary>Trait families choose theme variations; unknown traits use the neutral pill.</summary>
public static class TagStyles
{
    private static readonly Dictionary<string, string> Styles = new(StringComparer.OrdinalIgnoreCase);

    static TagStyles()
    {
        Add("TagAttack", "Attack", "Press", "Flourish", "Finisher", "Fatal", "Deadly", "Backstabber", "Forceful");
        Add("TagMove", "Move", "Teleportation", "Agile", "Finesse", "Sweep", "Reach", "Propulsive");
        Add("TagMagic", "Magical", "Arcane", "Occult", "Divine", "Primal", "Concentrate", "Cantrip", "Focus", "Mental", "Void", "Spirit");
        Add("TagDefense", "Healing", "Vitality", "Holy", "Fortune", "Bulwark", "Comfort", "Deflecting");
        Add("TagFire", "Fire", "Electricity");
        Add("TagCold", "Cold", "Water", "Air", "Sonic");
        Add("TagNature", "Acid", "Poison", "Disease", "Wood", "Plant", "Earth");
    }

    private static void Add(string style, params string[] tags)
    {
        foreach (string tag in tags) Styles.Add(tag, style);
    }

    public static string For(string tag) => Styles.GetValueOrDefault(tag.Split(' ')[0], "TagPill");
}
