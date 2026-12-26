using System;
using System.Collections.Generic;
using System.Linq;
using PF2e;
using PF2e.Data;
using PF2e.Hazards;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;
using Ungilded.Hazards;

namespace Ungilded.Freeplay;

/// <summary>A hazard dealt to a room, and what became of it. Saved with the room.</summary>
public sealed class DungeonHazardState
{
    public string Kind { get; set; } = "";
    public int Level { get; set; }
    public Vector2Int At { get; set; }
    public List<Vector2Int> Tiles { get; set; } = new();
    public Vector2Int Toward { get; set; }
    public int Reach { get; set; }
    /// <summary>The party has looked for it, and seen it.</summary>
    public bool Looked { get; set; }
    public bool Seen { get; set; }
    /// <summary>It is disabled or went off.</summary>
    public bool Done { get; set; }
    public bool WentOff { get; set; }
    /// <summary>The party has its experience for it.</summary>
    public bool Passed { get; set; }
    public List<Vector2Int> Rubble { get; set; } = new();

    public HazardKind Find() => HazardKind.Find(Kind);

    public HazardSite Site()
    {
        var hazard = new RoomHazard(Find(), Level, At, Tiles) { Seen = Seen, Spent = Done };
        hazard.Rubble.AddRange(Rubble);
        return new HazardSite(hazard, Toward, Reach, WentOff);
    }
}

/// <summary>Deals the hazards of a floor. The same seed deals the same hazards, whichever room is asked first.</summary>
public static class DungeonHazards
{
    private const double Chance = 1.0 / 3;
    private const int MostOnFloor = 2;
    private const int Salt = 7219;

    private static readonly Dictionary<string, string> KindOf = new()
    {
        ["tomb"] = HazardKind.DartPlate, ["forest"] = HazardKind.Snare, ["sewer"] = HazardKind.GasPocket, ["crypt"] = HazardKind.CrackedColumn,
    };

    /// <summary>What a hero does to a hazard with each skill that disables it.</summary>
    public static readonly IReadOnlyDictionary<(string Kind, Skill Skill), string> Verbs = new Dictionary<(string, Skill), string>
    {
        [(HazardKind.DartPlate, Skill.Thievery)] = "Wedge the plate", [(HazardKind.Snare, Skill.Survival)] = "Ease the sapling",
        [(HazardKind.Snare, Skill.Thievery)] = "Undo the noose", [(HazardKind.GasPocket, Skill.Crafting)] = "Plug the crack",
        [(HazardKind.GasPocket, Skill.Survival)] = "Fan it away",
    };

    /// <summary>The hazards of one room of a floor.</summary>
    public static List<DungeonHazardState> Deal(DungeonRun run, int floor, int room, int level, DungeonRooms rooms)
    {
        var data = run.Layout.Floors[floor];
        var dealt = Enumerable.Range(0, data.Rooms.Length)
            .Where(i => i != data.StartRoom && data.Rooms[i].Role == DungeonRole.Fight && KindOf.ContainsKey(data.Rooms[i].BiomeId))
            .Select(i => (Room: i, Roll: new Random(FreeplayRun.Mix(data.Rooms[i].Seed, i, Salt)).NextDouble()))
            .Where(r => r.Roll < Chance).OrderBy(r => r.Roll).Take(MostOnFloor);
        var hazards = new List<DungeonHazardState>();
        if (dealt.Any(r => r.Room == room) && HazardSites.Find(HazardKind.Find(KindOf[data.Rooms[room].BiomeId]), level, rooms.Ground(floor, room)) is { } hazard) hazards.Add(hazard);
        return hazards;
    }
}
