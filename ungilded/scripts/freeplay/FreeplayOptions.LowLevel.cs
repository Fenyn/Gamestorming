using System.Collections.Generic;
using System.Linq;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public static partial class FreeplayOptions
{
    /// <summary>In its own class: the fields of a partial class start in no fixed order.</summary>
    private static class Shared
    {
        /// <summary>Feats of one class that another hero's class also prints.</summary>
        internal static readonly (string Id, string[] Heroes)[] Feats =
        [
            ("youre-next", ["raven"]), ("quick-draw", ["thistle"]), ("twin-parry-fighter", ["thistle"]), ("cantrip-expansion", ["vasska"]),
            ("familiar", ["hazel"]), ("enhanced-familiar", ["hazel", "spore", "grub"]),
        ];
    }

    private static void AddLowLevelFeats(List<FreeplayOption> result)
    {
        foreach (var row in LowLevelFeats.All) result.Add(new(row.Id, Class, [row.Hero], row.Level, () => LowLevelFeats.Build(row)));
        foreach (var row in SkillFeats.All) result.Add(new(row.Id, Skill, [], row.Level, () => SkillFeats.Build(row)));
        foreach (var (id, heroes) in Shared.Feats)
        {
            int at = result.FindIndex(option => option.Id == id);
            result[at] = result[at] with { Heroes = result[at].Heroes.Union(heroes).ToArray() };
        }
    }

    /// <summary>The level at which the hero's class prints the feat. Tumble Behind is level 1 for a rogue and level 2 for a swashbuckler.</summary>
    private static bool ReachesLevel(FreeplayOption option, string heroId, int level)
        => level >= (heroId == "raven" && option.Id == "tumble-behind-swashbuckler" ? 2 : option.Level);
}
