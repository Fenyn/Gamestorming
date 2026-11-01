using System;
using System.Linq;

namespace Ungilded.Dev;

public partial class SpellVfxRange
{
    private static string? CoverageGroup(string[] args)
        => args.FirstOrDefault(arg => arg.StartsWith("--coverage=", StringComparison.Ordinal))?[11..];

    private static (string Id, string Hero, int Variant)[] CoverageCases(string group) => group switch
    {
        "elemental" => new[] { ("frostbite", "fenwick", -1), ("caustic-blast", "fenwick", -1),
            ("spout", "grub", -1), ("scatter-scree", "fenwick", -1), ("tangle-vine", "fenwick", -1), ("grease", "fenwick", 0) },
        "sacred" => new[] { ("divine-lance", "tharr", -1), ("heal", "tharr", 1),
            ("shield", "fenwick", -1), ("guidance", "tharr", -1), ("runic-weapon", "tharr", -1), ("sacred-beasts", "tharr", -1) },
        "arcane" => new[] { ("force-barrage", "fenwick", 2), ("slashing-gust", "grub", -1),
            ("haunting-hymn", "flick", -1), ("fear", "flick", -1), ("grim-tendrils", "fenwick", -1), ("breathe-fire", "fenwick", -1) },
        "ranked" => new[] { ("blazing-bolt", "fenwick", 2), ("splinter-volley", "fenwick", 1),
            ("noise-blast", "flick", -1), ("fireball", "fenwick", -1), ("lightning-bolt", "fenwick", -1),
            ("slow", "fenwick", -1), ("holy-light", "tharr", -1), ("admonishing-ray", "tharr", -1),
            ("bone-spray", "tharr", -1), ("agonizing-despair", "flick", -1), ("force-bolt", "fenwick", -1),
            ("freeplay-sudden-bolt", "fenwick", -1), ("crashing-wave", "grub", -1),
            ("blistering-invective", "flick", -1), ("stupefy", "flick", -1), ("sudden-blight", "tharr", -1),
            ("spirit-link", "tharr", -1), ("preset-heal", "tharr", 1), ("freeplay-harm", "tharr", 1) },
        _ => throw new ArgumentException("Unknown coverage group: " + group),
    };

    private static readonly (string Id, string Hero, int Variant)[] OcclusionCases =
    {
        ("void-warp", "flick", -1), ("ignition", "fenwick", -1), ("electric-arc", "fenwick", -1),
        ("heal", "tharr", 1), ("spout", "grub", -1),
    };
    private static readonly (string Id, string Hero, int Variant)[] LayeredCases =
    {
        ("ignition", "fenwick", -1), ("electric-arc", "fenwick", -1), ("haunting-hymn", "flick", -1),
        ("breathe-fire", "fenwick", -1), ("concordant-choir", "flick", 1), ("grim-tendrils", "fenwick", -1),
    };
    private static readonly (string Id, string Hero, int Variant)[] RankOneCases =
    {
        ("breathe-fire", "fenwick", -1), ("thunderstrike", "fenwick", -1),
        ("force-barrage", "fenwick", 2), ("chilling-spray", "grub", -1),
        ("acidic-burst", "fenwick", -1), ("concordant-choir", "flick", 1),
        ("grim-tendrils", "fenwick", -1), ("sacred-beasts", "tharr", -1),
        ("briny-bolt", "fenwick", -1), ("hydraulic-push", "fenwick", -1),
        ("runic-weapon", "tharr", -1), ("mystic-armor", "fenwick", -1),
        ("sure-strike", "fenwick", -1), ("bless", "tharr", -1), ("bane", "tharr", -1),
        ("heal", "tharr", 1), ("harm", "tharr", 1), ("soothe", "flick", -1),
        ("fear", "flick", -1), ("grease", "fenwick", 0), ("gust-of-wind", "grub", -1),
        ("wooden-fists", "grub", -1), ("signal-skyrocket", "fenwick", -1),
        ("spirit-link", "tharr", -1), ("kinetic-ram", "fenwick", 0),
    };

    private static readonly string[] SelfCasts = { "shield", "guidance", "mystic-armor", "sure-strike",
        "bless", "bane", "wooden-fists", "runic-weapon", "sanctuary" };
    private static readonly string[] AllyCasts = { "heal", "preset-heal", "soothe", "spirit-link" };

    private static string? CaptureFilter(string[] args)
        => args.FirstOrDefault(arg => arg.StartsWith("--spell=", StringComparison.Ordinal))?[8..];
}
