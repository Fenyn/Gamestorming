using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>On-screen words for targeting flat checks and tile light: a short tag for the preview
/// and the tile readout, and one or two plain sentences for their hovers.</summary>
public static class FlatCheckText
{
    /// <summary>"Concealed DC 5", "Hidden DC 11", or "Flat check DC n"; null without a check.</summary>
    public static string? Tag(int dc) => dc switch
    {
        <= 1 => null,
        5 => "Concealed DC 5",
        11 => "Hidden DC 11",
        _ => $"Flat check DC {dc}",
    };

    /// <summary>The hover for the attack preview. <paramref name="reason"/> is Core's name for the
    /// strictest source (StrikeResolver.GetTargetingFlatCheckDC).</summary>
    public static string? Note(int dc, string? reason)
    {
        if (dc <= 1) return null;
        string cause = reason switch
        {
            "dim light" => $"Dim light conceals the target, so the attack needs a DC {dc} flat check first.",
            "darkness" => $"Darkness hides the target, so the attack needs a DC {dc} flat check first.",
            "magical darkness" => $"Magical darkness conceals the target from darkvision, so the attack needs a DC {dc} flat check first.",
            "hidden" or "undetected" => $"The target is hidden, so the attack needs a DC {dc} flat check first.",
            "blinded" => $"A blinded attacker needs a DC {dc} flat check before every attack.",
            "dazzled" => $"A dazzled attacker needs a DC {dc} flat check before every attack.",
            _ => $"The target is concealed, so the attack needs a DC {dc} flat check first.",
        };
        return cause + " The chance shown includes that check.";
    }

    /// <summary>The tile readout's light label; null for bright light.</summary>
    public static string? Light(LightLevel level) => level switch
    {
        LightLevel.DimLight => "Dim light",
        LightLevel.Darkness => "Darkness",
        _ => null,
    };
}
