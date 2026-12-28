using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>Combat Flexibility: from level 9 a fighter has one more fighter feat of level 8 or lower, picked at daily preparations.</summary>
public static class FreeplayFlexibility
{
    internal const string Id = "combat-flexibility", Hover = "One more fighter feat of level 8 or lower. Pick it during daily preparations.";
    private const int FeatLevel = 8;
    /// <summary>A build with this daily feat has none, not even the default.</summary>
    private const string None = "";

    public static bool Applies(ICharacter? hero) => hero != null && RosterFeats.Has(hero, Id);

    /// <summary>The feats today's choice can take: the prerequisites hold and the hero does not have the feat.</summary>
    /// <param name="unlocked">The feats the save has learned, or null for every feat.</param>
    public static IReadOnlyList<FreeplayOption> Options(FreeplayBuild build, int level, IReadOnlySet<string>? unlocked)
    {
        var bare = Without(build);
        return Options(bare, PresetCharacters.BuildFreeplay(bare, level), unlocked);
    }

    private static List<FreeplayOption> Options(FreeplayBuild bare, PF2eCharacter hero, IReadOnlySet<string>? unlocked)
    {
        // A feat taken at level 10 counts as one the hero has.
        var held = bare.Copy();
        held.Picks = held.Picks.Select(pick => pick with { Level = System.Math.Min(pick.Level, FeatLevel) }).ToList();
        return FreeplayOptions.Eligible(held, new(FeatLevel, FreeplayOptions.Class), hero, unlocked);
    }

    private static FreeplayBuild Without(FreeplayBuild build)
    {
        var bare = build.Copy();
        bare.DailyFeat = None;
        return bare;
    }

    /// <summary>Today's feat: the saved choice while the hero can still take it, else a feat every save knows.</summary>
    /// <param name="hero">The hero before the daily feat joins.</param>
    internal static FreeplayOption? Today(FreeplayBuild build, PF2eCharacter hero)
    {
        if (!Applies(hero) || build.DailyFeat == None) return null;
        var options = Options(Without(build), hero, null);
        return options.FirstOrDefault(option => option.Id == build.DailyFeat)
            ?? FreeplayDefaults.Suggest(build.HeroId, options.Where(option => FreeplayUnlocks.Starters.Contains(option.Id)).ToList());
    }

    internal static FreeplayOption? Today(FreeplayBuild build, int level) => Today(build, PresetCharacters.BuildFreeplay(Without(build), level));

    /// <summary>The hero without today's feat, which meets no prerequisite of a permanent one.</summary>
    internal static PF2eCharacter Permanent(FreeplayBuild build, PF2eCharacter hero)
        => build.DailyFeat != None && Applies(hero) ? PresetCharacters.BuildFreeplay(Without(build), hero.Stats.Level) : hero;
}
