using System.Collections.Generic;
using System;

namespace Ungilded.Freeplay;

public sealed record FreeplayBlueprintReward(string Id, string Name, bool Armor);

/// <summary>The pending battle payout, shared by its preview and its eventual award.</summary>
public sealed record FreeplayCombatReward(int PartyXp, int RosterXp, int Gold,
    FreeplayBlueprintReward? Blueprint, IReadOnlyList<FreeplayAchievement> Achievements)
{
    /// <summary>Stash items by id that come with the win.</summary>
    public IReadOnlyDictionary<string, int> Items { get; init; } = new Dictionary<string, int>();

    /// <summary>The names of the feats the win opens.</summary>
    public IReadOnlyList<string> Feats { get; init; } = [];

    public static (int Level, int Experience) ProjectLevel(int level, int experience, int gain,
        int threshold, int maximumLevel, bool scaling = false)
        => ProjectLevel(level, experience, gain, maximumLevel, current => threshold * (scaling ? current : 1));

    public static (int Level, int Experience) ProjectLevel(int level, int experience, int gain,
        int maximumLevel, Func<int, int> threshold)
    {
        experience += gain;
        while (level < maximumLevel && experience >= threshold(level))
        {
            experience -= threshold(level);
            level++;
        }
        return (level, experience);
    }
}
