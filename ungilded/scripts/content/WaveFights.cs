using System.Collections.Generic;
using System.Linq;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Content;

/// <summary>The Prologue's lost fights, by the number their Encounter beats use.</summary>
public static class WaveFights
{
    /// <summary>The dead close in on the boys by the great tree at night, from several sides.</summary>
    public static readonly WaveFight FirstUndead = new()
    {
        Id = "first_undead",
        Encounter = 5,
        CreatureId = PrologueBestiary.ZombieId,
        Maker = HillUndead.Create,
        BiteStrike = "Jaws",
        OtherStrike = "Fist",
        Music = "hill_fight",
        LookId = "swing_night",
        Seed = 71005,
        FriendSafeRounds = 1,
        MapOffset = new PF2eVec(10, 5),
        Player = new PF2eVec(9, 7),
        Friend = new PF2eVec(8, 8),
        // Where the talk before the fight leaves them (scenes/world/landmarks/o4_swing.tscn), the farmer first, so that he also acts first of them.
        Start = new PF2eVec[] { new(5, 8), new(14, 7), new(10, 3), new(14, 3), new(14, 10) },
        StartArt = new Dictionary<int, string> { [0] = Farmer, [1] = OneArmedArt, [2] = "zombie-smith", [3] = "zombie-shepherd", [4] = "zombie-farmwife" },
        Looks = new[] { "zombie-carter", "zombie-smith", "zombie-shepherd", "zombie-farmwife", Farmer },
        Biter = Farmer,
        Entries = new PF2eVec[] { new(15, 4), new(3, 4), new(14, 10), new(2, 10), new(9, 12), new(16, 7), new(5, 3) },
        Ground = new[]
        {
            "##################",
            "####.###########.#",
            "###..#..##....####",
            "#.......##......##",
            "##..............##",
            "#................#",
            "##..,,,,,,,.....##",
            "#.,,,,,,,,,,.....#",
            ",,,,.............#",
            ",,..............##",
            "#...............##",
            "##.............###",
            "###.#..........###",
            "######.#.########.",
        },
    };

    /// <summary>The sprite name of the dead man with one arm.</summary>
    public const string OneArmedArt = "one-armed-dead";

    /// <summary>The one who bites the Friend. The picture of the bite shows this body.</summary>
    private const string Farmer = "zombie-farmer";

    /// <summary>An end of <see cref="FirstUndead"/> for a start of the story after it: the Friend hit, both boys near their places.</summary>
    public static readonly WaveFightEnd FirstUndeadEnd = new()
    {
        Player = new FightBody(20.5f, 11.5f, 1, 0),
        Friend = new FightBody(18.5f, 13.5f, -1, 0),
        Standing = new FightBody[]
        {
            new(17.5f, 13.5f, 1, 0, Farmer), new(21.5f, 12.5f, -1, 0, OneArmedArt), new(20.5f, 9.5f, 0, 1, "zombie-smith"),
            new(23.5f, 10.5f, -1, 0, "zombie-shepherd"), new(22.5f, 14.5f, -1, 0, "zombie-farmwife"),
        },
        Attacker = 0,
    };

    private static readonly IReadOnlyList<WaveFight> All = new[] { FirstUndead };

    /// <summary>The lost fight behind an Encounter beat's number, or null for a fight that can be won.</summary>
    public static WaveFight? Of(int encounter) => All.FirstOrDefault(f => f.Encounter == encounter);
}
