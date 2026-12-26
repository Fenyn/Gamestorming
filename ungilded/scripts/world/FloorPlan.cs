using System.Collections.Generic;
using PF2e.MapGen;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>How an exit joins its target: walked across a shared edge, a cut to a placed exit
/// elsewhere on the same floor, a climb to another floor, out of the field, or walked through into a
/// room that is built on its own (<see cref="IMadeRooms"/>).</summary>
public enum SegmentLinkKind
{
    Seam,
    Jump,
    Leave,
    Climb,
    Doorway,
}

/// <summary>One exit of a segment screen and where it leads.</summary>
public readonly record struct SegmentLink(
    string FromScreen, string FromExit, string ToScreen, string ToExit, SegmentLinkKind Kind);

/// <summary>
/// The plan of one floor, from <see cref="SegmentLayout.Build"/>. Placement is in global tiles: a
/// screen's layout tile t sits at global tile <c>Offsets[id] + t</c>, and global tile (x, y) spans
/// world x..x+1, z..z+1 on every floor. The merged <see cref="Layout"/> covers the bounding box of
/// the floor's screens; its tile (0, 0) is global tile <see cref="Origin"/>.
/// </summary>
public sealed class FloorPlan
{
    /// <summary>The floor index: 0 for the ground floor, negative below, positive above.</summary>
    public required int Floor { get; init; }

    public required MapLayout Layout { get; init; }

    /// <summary>Global tile of merged layout tile (0, 0).</summary>
    public required PF2eVec Origin { get; init; }

    public required IReadOnlyDictionary<string, ScreenDefinition> Screens { get; init; }

    /// <summary>Global tile of each screen's layout tile (0, 0).</summary>
    public required IReadOnlyDictionary<string, PF2eVec> Offsets { get; init; }

    /// <summary>Each screen's rect in global tiles.</summary>
    public required IReadOnlyDictionary<string, TileRect> Rooms { get; init; }

    public required IReadOnlyList<SegmentLink> Links { get; init; }

    /// <summary>Exits whose target screen is not in this segment, one line each.</summary>
    public required IReadOnlyList<string> Pending { get; init; }

    /// <summary>Screens placed with no authored offset, one line each.</summary>
    public required IReadOnlyList<string> AutoPlaced { get; init; }

    /// <summary>Global tile of an exit.</summary>
    public PF2eVec ExitTile(string screen, string exit)
    {
        foreach (var data in Screens[screen].Exits)
            if (data.Id == exit) return Global(screen, data.Tile);
        throw new KeyNotFoundException($"Segment has no exit '{screen}:{exit}'.");
    }

    public PF2eVec Global(string screen, PF2eVec tile)
    {
        var offset = Offsets[screen];
        return new PF2eVec(offset.x + tile.x, offset.y + tile.y);
    }

    /// <summary>Merged layout tile of a global tile.</summary>
    public PF2eVec Merged(PF2eVec global) => new(global.x - Origin.x, global.y - Origin.y);

    /// <summary>North, east, south, west: the four steps to a tile's neighbours.</summary>
    public static readonly PF2eVec[] Sides = { new(0, -1), new(1, 0), new(0, 1), new(-1, 0) };

    /// <summary>The global tile the party lands on for an exit, and the inward step: the floor tile
    /// beside the exit on the side away from the wall or screen edge, else any floor beside it, else
    /// the exit tile itself with no step.</summary>
    public (PF2eVec Tile, PF2eVec Inward) ArrivalTile(string screen, string exit)
    {
        var tile = ExitTile(screen, exit);
        foreach (var step in Sides)
        {
            var into = new PF2eVec(tile.x + step.x, tile.y + step.y);
            var back = new PF2eVec(tile.x - step.x, tile.y - step.y);
            if (IsFloor(into) && !IsFloor(back)) return (into, step);
        }
        foreach (var step in Sides)
        {
            var into = new PF2eVec(tile.x + step.x, tile.y + step.y);
            if (IsFloor(into)) return (into, step);
        }
        return (tile, new PF2eVec(0, 0));
    }

    /// <summary>True when a global tile is walkable floor of some room.</summary>
    public bool IsFloor(PF2eVec global)
    {
        var merged = Merged(global);
        return Layout.GetTile(merged.x, merged.y) is TileRole.Ground or TileRole.Bridge or TileRole.DifficultTerrain;
    }

    /// <summary>The room that holds a global tile, or null. Where room rects overlap, the room that
    /// painted the tile wins.</summary>
    public string? RoomAt(PF2eVec global)
    {
        string? fallback = null;
        foreach (var (id, rect) in Rooms)
        {
            if (!rect.Contains(global.x, global.y)) continue;
            var offset = Offsets[id];
            if (Screens[id].Layout.GetTile(global.x - offset.x, global.y - offset.y) != TileRole.Empty) return id;
            fallback ??= id;
        }
        return fallback;
    }
}
