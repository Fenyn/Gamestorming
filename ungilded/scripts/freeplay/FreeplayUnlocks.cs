using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Freeplay;

/// <summary>Something that happens once in a save, and the options and heroes it opens. A story event and a step of a hero's chain go through
/// <see cref="FreeplayProgress.UnlockStory"/>. A building or a boss is in <see cref="HomeRoster.Firsts"/>.</summary>
public sealed record FreeplayStory(string Id, string Label, IReadOnlyList<string> Options, IReadOnlyList<string> Heroes)
{
    /// <summary>The building it waits for. While the game has no such building, its options are open.</summary>
    public string? Building { get; init; }

    /// <summary>The hero whose class feats beyond the default path it opens.</summary>
    public string? FeatsOf { get; init; }

    /// <summary>The hero whose other class specialties it opens.</summary>
    public string? SpecialtiesOf { get; init; }

    public bool Opens(string key, string heroId) => Options.Contains(key)
        || (FreeplayUnlocks.IsSpecialty(key) ? SpecialtiesOf == heroId : FeatsOf == heroId && FreeplayOptions.Find(key).Slot == FreeplayOptions.Class);
}

/// <summary>What opens the options that are not on a hero's default path.</summary>
public static class FreeplayUnlocks
{
    public const string ArkusStory = "hero_arkus_mine", JosenStory = "hero_josen_infirmary", SporeStory = "hero_spore_forest";

    /// <summary>What opens options and brings heroes at home. An option no row names is open, and a specialty no row names is locked. The steps
    /// of a hero's story chain go here, with an id from <see cref="ChainStep"/>.</summary>
    private static readonly FreeplayStory[] Events =
    [
        new(ArkusStory, "Old mine", [], ["arkus"]),
        new(JosenStory, "Infirmary", [], ["josen"]),
        new(SporeStory, "Old forest", [], ["spore"]),
        new(HomeRoster.BuildingFirst("infirmary", 1), "Infirmary", ["medic-dedication", "treat-condition"], []) { Building = "infirmary" },
        new(TripPlace.BossFirst("graveyard_crypt"), "Graveyard crypt", ["marshal-dedication", "inspiring-marshal-stance"], []),
        new(TripPlace.BossFirst("old_forest"), "Old forest", ["archer-dedication"], []),
    ];

    /// <summary>The event id of a step of a hero's story chain.</summary>
    public static string ChainStep(string heroId, string step) => $"chain:{heroId}:{step}";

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

    /// <summary>Whether a hero can choose the option in this save. In Freeplay only the battle rewards are locked.</summary>
    public static bool IsOpen(string key, string heroId, FreeplayProgress progress)
    {
        if (progress.Unlocked.Contains(key)) return true;
        heroId = FreeplayRoster.ClassId(heroId);
        if (progress.Home is not { } home) return !FreeplayAchievements.All.Any(reward => reward.OptionIds.Contains(key));
        var openers = Events.Where(story => story.Opens(key, heroId)).ToArray();
        return openers.Length == 0 ? !IsSpecialty(key) : openers.Any(story => progress.Stories.Contains(story.Id) || home.Firsts.Contains(story.Id)
            || story.Building is { } building && !home.Buildings.Contains(building));
    }

    /// <summary>The name of what opens a locked option, or empty.</summary>
    public static string Source(string key, string heroId, FreeplayProgress progress)
        => (progress.Home == null ? Stories : Events).FirstOrDefault(story => story.Opens(key, FreeplayRoster.ClassId(heroId)))?.Label ?? "";

    /// <summary>The names of the options an event opens at home that the save does not have.</summary>
    public static IReadOnlyList<string> OpenedBy(string id, FreeplayProgress progress) => Events.Where(story => story.Id == id)
        .SelectMany(story => story.Options).Where(key => !progress.Unlocked.Contains(key)).Select(key => FreeplayOptions.Find(key).Name).ToArray();

    /// <summary>The option, or every variant of a feat that has variants.</summary>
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
