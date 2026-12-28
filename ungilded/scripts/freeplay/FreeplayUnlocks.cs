using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Freeplay;

/// <summary>Where an option comes from: free, points, or a story event with its label.</summary>
public sealed record FreeplaySource(int? Points = null, string? StoryId = null, string StoryLabel = "");

/// <summary>A story event, and the options and heroes it opens. <see cref="FreeplayProgress.UnlockStory"/> takes the id.</summary>
public sealed record FreeplayStory(string Id, string Label, IReadOnlyList<string> Options, IReadOnlyList<string> Heroes);

public static class FreeplayUnlocks
{
    public const string ArkusStory = "hero_arkus_mine", JosenStory = "hero_josen_infirmary", SporeStory = "hero_spore_forest";

    /// <summary>Events that are not battle rewards. Homestead buildings go here.</summary>
    private static readonly FreeplayStory[] Events =
    [
        new(ArkusStory, "Old mine", [], ["arkus"]),
        new(JosenStory, "Infirmary", [], ["josen"]),
        new(SporeStory, "Old forest", [], ["spore"]),
    ];

    public static readonly IReadOnlyList<FreeplayStory> Stories = FreeplayAchievements.All
        .Select(a => new FreeplayStory(a.Id, a.Goal, a.OptionIds, a.HeroId is { } hero ? [hero] : [])).Concat(Events).ToArray();

    /// <summary>Open from the start: the default path of every hero.</summary>
    public static readonly IReadOnlySet<string> Starters = FreeplayOptions.StarterUnlocks
        .Concat(FreeplayDefaults.Options).Concat(FreeplaySpecialties.Defaults).ToHashSet();

    public static readonly IReadOnlySet<string> Known = FreeplayOptions.All.Select(o => o.Id)
        .Concat(FreeplaySpecialties.All.Select(s => s.Key)).ToHashSet();

    public static bool IsSpecialty(string key) => key.Contains(':');

    public static FreeplayStory? HeroStory(string heroId) => Stories.FirstOrDefault(story => story.Heroes.Contains(heroId));

    /// <summary>The event that brings the hero in this save. At home a battle reward brings nobody.</summary>
    public static FreeplayStory? HeroStory(string heroId, FreeplayProgress progress)
        => progress.Home == null ? HeroStory(heroId) : Events.FirstOrDefault(story => story.Heroes.Contains(heroId));

    public static FreeplaySource Source(string key, FreeplayRules rules, FreeplayProgress progress)
    {
        if (Starters.Contains(key)) return new();
        if ((progress.Home == null ? Stories : Events).FirstOrDefault(story => story.Options.Contains(key)) is { } story) return new(null, story.Id, story.Label);
        return new(IsSpecialty(key) ? rules.SpecialtyCost : rules.FeatCost);
    }

    /// <summary>The options one purchase opens: a feat with variants opens all of them.</summary>
    public static IEnumerable<string> Bundle(string key)
        => FreeplayFamily.Of(key) is { } family ? FreeplayOptions.All.Where(o => family.Holds(o.Id)).Select(o => o.Id) : [key];

    /// <summary>Every option a build uses.</summary>
    public static IEnumerable<string> Used(FreeplayBuild build)
        => FreeplaySpecialties.Current(build).Select(s => s.Key).Concat(build.Picks.Select(p => p.Option))
            .Concat(build.DailyFeat is { Length: > 0 } today && Known.Contains(today) ? [today] : []);
}

/// <summary>Feats that differ in one choice, such as a domain. The lists show them as one feat.</summary>
public sealed record FreeplayFamily(string Prefix, string Name, string Suffix = "")
{
    private static readonly FreeplayFamily[] All =
    [
        new("domain-initiate-", "Domain Initiate"), new("expanded-domain-initiate-", "Expanded Domain Initiate"),
        new("advanced-weapon-training-", "Advanced Weapon Training", "-fighter"),
    ];

    public static FreeplayFamily? Of(string optionId) => All.FirstOrDefault(family => family.Holds(optionId));

    public bool Holds(string optionId) => optionId.StartsWith(Prefix);

    public string Variant(string optionId) => Presets.RosterFeats.Name(optionId[Prefix.Length..^Suffix.Length]);
}
