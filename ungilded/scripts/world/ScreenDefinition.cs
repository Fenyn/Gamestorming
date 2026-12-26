using System.Collections.Generic;
using PF2e.MapGen;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>An exit as read from a screen: its id, its layout tile, where it leads, and the story
/// spot that opens it (<see cref="Gate"/>, "screen:spot", or empty for an exit that is always open).
/// A <see cref="Keyed"/> gate's spot holds its key, and the gate opens when the party brings it.</summary>
public readonly record struct ScreenExitData(string Id, PF2eVec Tile, string TargetScreen, string TargetExit, bool Stairs = false, string Gate = "",
    bool Keyed = false, bool Doorway = false)
{
    /// <summary>The screen and spot of <see cref="Gate"/>, or null when the exit is always open.</summary>
    public (string Screen, string Spot)? GateSpot
    {
        get
        {
            int colon = Gate.IndexOf(':');
            return Gate.Length == 0 || colon <= 0 ? null : (Gate[..colon], Gate[(colon + 1)..]);
        }
    }

    /// <summary>The target screen name that means leave the field.</summary>
    public const string LeaveTarget = "title";

    /// <summary>True when the exit leaves the field instead of leading to a screen.</summary>
    public bool LeavesField => TargetScreen == LeaveTarget;
}

/// <summary>A story spot as read from a screen: its id, its north-west layout tile, what sets it
/// off, the beat, and its size in tiles.</summary>
public readonly record struct ScreenSpotData(string Id, PF2eVec Tile, StorySpotKind Kind, string BeatId, PF2eVec Size);

/// <summary>A roamer as read from a screen: its id (the mark's node name), its home layout tile,
/// the encounter table it rolls and how many tiles it wanders from home.</summary>
public readonly record struct ScreenRoamerData(string Id, PF2eVec Tile, string Table, int Range);

/// <summary>One creature of a story pack as read from a screen: its id (the mark's node name), its
/// layout tile, the <see cref="Ungilded.Content.PrologueBestiary"/> creature it shows, the story spot
/// whose fight it previews, and the way it faces (x along +X, y along +Z; zero faces the spot).</summary>
public readonly record struct ScreenPackData(string Id, PF2eVec Tile, string Creature, string Spot, PF2eVec Facing,
    IReadOnlyList<PF2eVec> Grates, PackMode Mode = PackMode.Both)
{
    /// <summary>True when the pack stands in the Tutorial (<paramref name="tutorial"/>) or in Story mode.</summary>
    public bool StandsIn(bool tutorial) => Mode == PackMode.Both || Mode == PackMode.Tutorial == tutorial;
}

/// <summary>
/// A field screen as <see cref="GridMapLayoutReader"/> reads it from its scene. Tiles are layout
/// coordinates. Layout tile (0, 0) is GridMap cell (<see cref="Origin"/>.x, level, <see cref="Origin"/>.y),
/// the minimum corner of the painted cells.
/// </summary>
public sealed class ScreenDefinition
{
    public required MapLayout Layout { get; init; }

    public required HaloPlan Halo { get; init; }

    public required string BiomeId { get; init; }

    public required int Seed { get; init; }

    public required string StartExit { get; init; }

    /// <summary>GridMap cell (x, z) of layout tile (0, 0).</summary>
    public required PF2eVec Origin { get; init; }

    public required IReadOnlyList<ScreenExitData> Exits { get; init; }

    public required IReadOnlyList<ScreenSpotData> Spots { get; init; }

    /// <summary>The floor the screen stands on: 0 the ground floor, negative below, positive above.</summary>
    public required int Floor { get; init; }

    /// <summary>The camera's start yaw on this screen, degrees.</summary>
    public required float StartYaw { get; init; }

    /// <summary>Authored wall torches, in layout tiles. Empty leaves the torches to the dressing.</summary>
    public required IReadOnlyList<Ungilded.Look.AuthoredTorch> Torches { get; init; }

    /// <summary>Authored interactables (skeleton, sigil, sluice, grate), in layout tiles.</summary>
    public required IReadOnlyList<Ungilded.Look.PropSite> Props { get; init; }

    /// <summary>Authored roamers, home tiles in layout tiles.</summary>
    public required IReadOnlyList<ScreenRoamerData> Roamers { get; init; }

    /// <summary>Authored story pack creatures, in line order, tiles in layout tiles.</summary>
    public IReadOnlyList<ScreenPackData> Packs { get; init; } = System.Array.Empty<ScreenPackData>();

    public int Width => Layout.Width;

    public int Height => Layout.Height;
}
