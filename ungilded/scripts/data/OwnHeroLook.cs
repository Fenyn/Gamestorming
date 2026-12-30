using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Data;

/// <summary>A part or a color of the hero's sprite that the player chooses. An option with an empty id is "None".</summary>
public sealed record LookPart(string Id, string Name, string Default, params string[] Options);

/// <summary>Every choice of the look of the player's own hero. The ids are those of assets/sprites/heroes/own.</summary>
public static class OwnHeroLook
{
    public const string Hair = "hair_style", Face = "face", Beard = "beard", Headwear = "headwear", Outfit = "outfit";
    private const string Skin = "skin", HairColor = "hair", Eyes = "eyes", Main = "main", Second = "second";

    private static readonly string[] Cloth =
    [
        "linen", "oat", "wool_grey", "soot", "drab", "brown", "dark_brown", "leather", "ochre", "mustard", "gold", "olive", "moss", "teal", "blue", "slate", "rust",
    ];

    /// <summary>In the order of the rows on the Character page.</summary>
    public static readonly IReadOnlyList<LookPart> Parts =
    [
        new(Skin, "Skin", "fair", "fair", "tanned", "dark"),
        new(Hair, "Hair", "tousled", "tousled", "curls", "braid", "cropped", "tied", "long", "bob", "thinning"),
        new(HairColor, "Hair color", "auburn", "brown", "light_brown", "black", "fair", "auburn", "grey", "white"),
        new(Eyes, "Eyes", "blue", "blue", "green", "brown", "grey"),
        new(Face, "Face", "plain", "plain", "bright", "stern", "freckled"),
        new(Beard, "Beard", "", "", "short", "full", "moustache", "goatee"),
        new(Headwear, "Headwear", "", "", "hat", "cap", "hood", "scarf"),
        new(Outfit, "Outfit", "jerkin", "jerkin", "tunic", "coat", "apron", "robe", "gambeson"),
        new(Main, "Outfit color", "moss", Cloth),
        new(Second, "Second color", "mustard", Cloth),
    ];

    /// <summary>The parts that are colors.</summary>
    public static readonly IReadOnlyList<string> Colors = [Skin, HairColor, Eyes, Main, Second];

    public static readonly IReadOnlyDictionary<string, string> Default = Parts.ToDictionary(part => part.Id, part => part.Default);

    /// <summary>The option of a part in a look, or the default when it has none the game knows.</summary>
    public static string Of(IReadOnlyDictionary<string, string> look, LookPart part)
        => look.TryGetValue(part.Id, out var option) && part.Options.Contains(option) ? option : part.Default;

    public static Dictionary<string, string> Complete(IReadOnlyDictionary<string, string> look) => Parts.ToDictionary(part => part.Id, part => Of(look, part));

    /// <summary>Any look. Half the heroes have no beard and half have a bare head, and the two outfit colors differ.</summary>
    public static Dictionary<string, string> Random(Random dice)
    {
        var look = Parts.ToDictionary(part => part.Id, part => part.Options[0].Length == 0 && dice.Next(2) == 0 ? "" : part.Options[dice.Next(part.Options.Length)]);
        while (look[Second] == look[Main]) look[Second] = Cloth[dice.Next(Cloth.Length)];
        return look;
    }

    /// <summary>The words for an option.</summary>
    public static string Word(string option) => option.Length == 0 ? "None" : char.ToUpperInvariant(option[0]) + option[1..].Replace('_', ' ');
}
