using System.Collections.Generic;
using System.Linq;
using PF2e.RuleEvents;
using Ungilded.Presets;
using Ungilded.Rules;

namespace Ungilded.Freeplay;

public static partial class FreeplayOptions
{
    /// <summary>A class feature that lets the hero choose between options, such as the champion's devotion.</summary>
    public const string Feature = "Class feature";

    /// <summary>Tables in their own class: the fields of a partial class start in no fixed order.</summary>
    private static class ClassChoices
    {
        /// <summary>The levels at which each class makes such a choice.</summary>
        internal static readonly Dictionary<string, int[]> FeatureLevels = new() { ["Champion"] = [1, 3], ["Thaumaturge"] = [5, 7] };

        internal static readonly string[] FeatureIds = [.. ChampionActions.Devotions, .. ChampionBlessings.Ids, AmuletReaction.Id, WeaponImplement.Id, .. ImplementAdept.Ids];

        /// <summary>The lessons a witch can take with Basic Lesson. A witch learns one.</summary>
        internal static readonly HashSet<string> Lessons = ["basic-lesson", .. RosterFeats.Lessons];
    }

    private static bool HasFeatureChoice(string cls, int level) => ClassChoices.FeatureLevels.TryGetValue(cls, out var levels) && levels.Contains(level);

    private static void AddClassFeatureOptions(List<FreeplayOption> result)
    {
        foreach (string id in ChampionActions.Devotions) result.Add(new(id, Feature, ["aldric"], 1, () => ChampionActions.Devotion(id)));
        foreach (string id in ChampionBlessings.Ids) result.Add(new(id, Feature, ["aldric"], 3, () => ChampionBlessings.Create(id)));
        result.Add(new(AmuletReaction.Id, Feature, ["hazel"], 5, () => new AmuletReaction()));
        result.Add(new(WeaponImplement.Id, Feature, ["hazel"], 5, WeaponImplement.Create));
        foreach (string id in ImplementAdept.Ids) result.Add(new(id, Feature, ["hazel"], 7, () => ImplementAdept.Create(id)));
        foreach (string id in RosterFeats.Lessons) result.Add(new(id, Class, ["spore"], 2, () => RosterFeats.Build(id)));
    }

    /// <summary>The option a hero has while its class feature choice of <paramref name="level"/> is open, or null.</summary>
    internal static CharacterFeature? DefaultFeature(string heroId, int level)
        => HasFeatureChoice(FreeplayRoster.Find(heroId).Class, level)
            ? All.First(option => option.Slot == Feature && option.Level == level && option.Heroes.Contains(FreeplayRoster.ClassId(heroId))).Factory() : null;
}
