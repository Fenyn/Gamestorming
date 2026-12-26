using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Hazards;
using PF2e.MapGen.Dungeons;
using Ungilded.Hazards;
using Ungilded.Terrain;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Freeplay;

/// <summary>The hazards of the rooms.</summary>
public sealed partial class DungeonRooms
{
    private const string HazardId = "hazard";

    private IReadOnlyList<DungeonHazardState> Hazards(int floor, int room) => _run.State(floor, room).Hazards ?? (IReadOnlyList<DungeonHazardState>)Array.Empty<DungeonHazardState>();

    public static string HazardSpotId(DungeonHazardState hazard) => $"{HazardId}{hazard.At.x}_{hazard.At.y}";

    /// <summary>The hazard of a spot in a room, or null for any other spot.</summary>
    public DungeonHazardState? HazardHere(string room, string spot)
    {
        var (floor, index) = DungeonRun.Parse(room);
        return Hazards(floor, index).FirstOrDefault(hazard => HazardSpotId(hazard) == spot);
    }

    /// <summary>A room as <see cref="HazardSites"/> looks at it.</summary>
    public HazardGround Ground(int floor, int room)
    {
        var data = _run.Layout.Floors[floor].Rooms[room];
        var layout = data.Build();
        foreach (var door in data.Doors.Where(door => !door.Used)) RoomWalk.WallUp(layout, door.Exit);
        var places = Places(floor, room);
        var dressing = Dressing(floor, room);
        var under = places.At.SelectMany(pair => DungeonPlaces.Under(pair.Key, pair.Value)).ToHashSet();
        var finds = dressing?.Finds.Select(find => RoomDressing.SquareOf(find, layout.Mirrored)) ?? Enumerable.Empty<PF2eVec>();
        var pieces = (dressing?.Pieces ?? new()).SelectMany(piece => layout.Mirrored ? piece.MirroredPlaces : piece.Places).Select(at => new Vector2(at.Origin.X, at.Origin.Z)).ToList();
        return new HazardGround(layout, data, places.Foes, under.Concat(finds).Append(places.Foes).ToHashSet(), under,
            square => pieces.Select(at => at.DistanceTo(new Vector2(square.x + 0.5f, square.y + 0.5f))).DefaultIfEmpty(float.MaxValue).Min());
    }

    /// <summary>Squares nobody walks on because a column stands there.</summary>
    private IEnumerable<PF2eVec> Columns(int floor, int room)
        => Hazards(floor, room).Where(hazard => !hazard.Done && hazard.Find().Spring == HazardSpring.Push).Select(hazard => hazard.At);

    private void StandHazards(ScreenScene scene, int floor, int room)
    {
        foreach (var hazard in Hazards(floor, room))
        {
            var site = hazard.Site();
            var spot = _kit.HazardSpotScene.Instantiate<HazardSpot>();
            spot.Name = spot.Id = spot.BeatId = HazardSpotId(hazard);
            spot.Kind = StorySpotKind.Examine;
            spot.Use = site.Hazard.Kind.Name;
            spot.Position = Centre(hazard.At);
            spot.Stand(_kit.Hazards.Stand(site), site, hazard.Tiles.Max(tile => DungeonPlaces.Far(tile, hazard.At)) + SpotReach);
            scene.Spots.AddChild(spot);
        }
    }

    /// <summary>The party works on a hazard it has seen, once the monsters are gone.</summary>
    private bool IsOpen(DungeonHazardState hazard, int floor, int room)
        => hazard is { Seen: true, Done: false } && hazard.Find().Disables.Count > 0 && _run.State(floor, room).Foes.Count == 0;
}
