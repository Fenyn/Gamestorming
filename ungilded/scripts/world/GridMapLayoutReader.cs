using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Grid;
using PF2e.MapGen;
using PF2e.MapGen.Biomes;
using Ungilded.Content;
using Ungilded.Look;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// Reads a field screen's painted <see cref="GridMap"/>, exits and spots into a
/// <see cref="ScreenDefinition"/>. The layout spans the used rect of the cells: layout tile (0, 0) is
/// the painted cell with the smallest x and z. Unpainted tiles are <see cref="TileRole.Empty"/>.
/// Where cells are stacked in one column the highest one wins. Roles, surfaces and corner heights
/// follow the palette table in <c>engineering/screens.md</c>.
/// </summary>
public static class GridMapLayoutReader
{
    private readonly record struct Cell(int Level, int Item, int Orientation);

    public static ScreenDefinition Read(ScreenScene scene)
    {
        var cells = scene.Cells;
        if (cells.Transform != Transform3D.Identity)
            GD.PushWarning($"[GridMapLayoutReader] '{scene.ScreenId}': Cells is moved off the screen root; tiles and exits will not line up.");

        var columns = Columns(cells);
        if (columns.Count == 0)
            throw new InvalidOperationException($"Screen '{scene.ScreenId}' has no painted cells.");

        int minX = int.MaxValue, minZ = int.MaxValue, maxX = int.MinValue, maxZ = int.MinValue;
        foreach (var (x, z) in columns.Keys)
        {
            minX = Math.Min(minX, x);
            minZ = Math.Min(minZ, z);
            maxX = Math.Max(maxX, x);
            maxZ = Math.Max(maxZ, z);
        }
        var origin = new PF2eVec(minX, minZ);

        var biome = MapGenRegistry.GetBiome(scene.BiomeId);
        var layout = new MapLayout
        {
            Name = scene.ScreenId,
            Seed = scene.Seed,
            DeploymentZones = Array.Empty<DeploymentZoneData>(),
        };
        layout.Initialize(maxX - minX + 1, maxZ - minZ + 1);

        foreach (var ((x, z), cell) in columns)
            Paint(layout, biome, x - minX, z - minZ, cell);
        if (OpenAir.Is(scene.BiomeId)) OpenAir.Soften(layout, biome.WallHeight);

        var spots = ReadSpots(scene, layout, origin);
        return new ScreenDefinition
        {
            Layout = layout,
            Halo = new HaloPlan(),
            BiomeId = scene.BiomeId,
            Seed = scene.Seed,
            StartExit = scene.StartExit,
            Origin = origin,
            Exits = ReadExits(scene, layout, origin, spots),
            Spots = spots,
            StartYaw = scene.StartYaw,
            Floor = scene.Floor,
            Torches = ReadTorches(scene, layout, origin),
            Props = ReadProps(scene, layout, origin),
            Roamers = ReadRoamers(scene, layout, origin),
            Packs = ReadPacks(scene, layout, origin, spots),
        };
    }

    private static Dictionary<(int X, int Z), Cell> Columns(GridMap cells)
    {
        var columns = new Dictionary<(int X, int Z), Cell>();
        foreach (var used in cells.GetUsedCells())
        {
            if (columns.TryGetValue((used.X, used.Z), out var top) && top.Level >= used.Y) continue;
            columns[(used.X, used.Z)] = new Cell(used.Y, cells.GetCellItem(used), cells.GetCellItemOrientation(used));
        }
        return columns;
    }

    private static void Paint(MapLayout layout, BiomeDefinition biome, int x, int y, Cell cell)
    {
        int ground = cell.Level * ScreenPalette.CornerUnitsPerLevel;
        var (role, surface, corners) = cell.Item switch
        {
            ScreenPalette.Floor => (TileRole.Ground, biome.DefaultGroundSurface, TileCornerHeights.Flat(ground)),
            ScreenPalette.Wall => (TileRole.Wall, biome.DefaultWallSurface, TileCornerHeights.Flat(ground + biome.WallHeight)),
            ScreenPalette.Pillar => (TileRole.Wall, biome.DefaultWallSurface,
                TileCornerHeights.Flat(ground + SewerBoard.PillarHeightUnits)),
            ScreenPalette.Channel => (TileRole.Water, SurfaceType.Water,
                TileCornerHeights.Flat(ground - ScreenPalette.ChannelRecessUnits)),
            ScreenPalette.Sludge => (TileRole.DifficultTerrain, biome.DefaultDifficultSurface, TileCornerHeights.Flat(ground)),
            ScreenPalette.Bridge => (TileRole.Bridge, SurfaceType.Stone, TileCornerHeights.Flat(ground)),
            ScreenPalette.Road => (TileRole.Ground, SurfaceType.Dirt, TileCornerHeights.Flat(ground)),
            ScreenPalette.Paving => (TileRole.Ground, SurfaceType.Stone, TileCornerHeights.Flat(ground)),
            ScreenPalette.Flowers => (TileRole.Ground, biome.DefaultGroundSurface, TileCornerHeights.Flat(ground)),
            ScreenPalette.Rock or ScreenPalette.Column => (TileRole.Wall, biome.DefaultGroundSurface, TileCornerHeights.Flat(ground + biome.WallHeight)),
            ScreenPalette.Ramp => (TileRole.Ground, biome.DefaultGroundSurface, RampCorners(ground, cell.Orientation, layout.Name, x, y)),
            _ => throw new InvalidOperationException($"Screen '{layout.Name}' tile ({x}, {y}): unknown palette item {cell.Item}."),
        };

        if (cell.Item == ScreenPalette.Pillar && OpenAir.Is(biome.Id)) (role, surface) = (TileRole.Cover, SurfaceType.Stone);
        if (cell.Item == ScreenPalette.Rock) layout.SetFeatures(x, y, SquareFeature.Object);
        if (cell.Item == ScreenPalette.Column) layout.SetFeatures(x, y, SquareFeature.Object | SquareFeature.Tall);
        if (cell.Item == ScreenPalette.Flowers) layout.SetFeatureLabel(x, y, OpenAir.FlowersLabel);

        layout.SetTile(x, y, role);
        layout.SetSurface(x, y, surface);
        layout.SetTerrainDifficulty(x, y, role == TileRole.DifficultTerrain ? TerrainDifficulty.Difficult : TerrainDifficulty.Normal);
        layout.SetElevation(x, y, TileCornerHeights.ToElevationsFloor(ground));
        layout.SetCornerHeights(x, y, corners);
    }

    /// <summary>A ramp's corners. <see cref="TileCornerHeights"/> names +Z as north (NW and NE sit at
    /// world z = y + 1), so a ramp high toward −Z raises SW and SE.</summary>
    private static TileCornerHeights RampCorners(int low, int orientation, string screen, int x, int y)
    {
        int high = low + ScreenPalette.RampRiseUnits;
        return orientation switch
        {
            ScreenPalette.RampHighNorth => new TileCornerHeights { NW = low, NE = low, SE = high, SW = high },
            ScreenPalette.RampHighEast => new TileCornerHeights { NW = low, NE = high, SE = high, SW = low },
            ScreenPalette.RampHighSouth => new TileCornerHeights { NW = high, NE = high, SE = low, SW = low },
            ScreenPalette.RampHighWest => new TileCornerHeights { NW = high, NE = low, SE = low, SW = high },
            _ => throw new InvalidOperationException(
                $"Screen '{screen}' tile ({x}, {y}): ramp orientation {orientation} is not one of 0, 16, 10, 22."),
        };
    }

    private static List<ScreenExitData> ReadExits(ScreenScene scene, MapLayout layout, PF2eVec origin, List<ScreenSpotData> spots)
    {
        var exits = new List<ScreenExitData>();
        foreach (var child in scene.Exits.GetChildren())
            if (child is ScreenExit exit)
            {
                if (exit.TargetScreen == "")
                    throw new InvalidOperationException(
                        $"Screen '{scene.ScreenId}': exit '{exit.Id}' has no target; write '{ScreenExit.LeaveTarget}' to leave the field.");
                exits.Add(new ScreenExitData(exit.Id, TileOf(scene, exit, layout, origin), exit.TargetScreen, exit.TargetExit,
                    exit.Stairs, GateOf(scene, exit, spots), exit.Keyed, Doorway: exit.Door.Length > 0));
            }
        return exits;
    }

    /// <summary>The exit's gate as "screen:spot": a bare spot id names this screen's spot, which
    /// must exist; a "screen:spot" of another screen is taken as written.</summary>
    private static string GateOf(ScreenScene scene, ScreenExit exit, List<ScreenSpotData> spots)
    {
        if (exit.Gate.Length == 0) return "";
        if (exit.Gate.Contains(':')) return exit.Gate;
        if (!spots.Any(s => s.Id == exit.Gate))
            throw new InvalidOperationException($"Screen '{scene.ScreenId}': exit '{exit.Id}' is gated by spot '{exit.Gate}', which it does not have.");
        return $"{scene.ScreenId}:{exit.Gate}";
    }

    private static List<ScreenSpotData> ReadSpots(ScreenScene scene, MapLayout layout, PF2eVec origin)
    {
        var spots = new List<ScreenSpotData>();
        foreach (var child in scene.Spots.GetChildren())
            if (child is StorySpot spot)
            {
                // The node stands at the centre of its area; the tile is the area's north-west one.
                var halfSpan = new Vector3((spot.Size.X - 1) * 0.5f, 0f, (spot.Size.Y - 1) * 0.5f);
                var tile = TileOf(scene, spot, layout, origin, -halfSpan);
                spots.Add(new ScreenSpotData(spot.Id, tile, spot.Kind, spot.BeatId, new PF2eVec(spot.Size.X, spot.Size.Y)));
            }
        return spots;
    }

    private static List<PropSite> ReadProps(ScreenScene scene, MapLayout layout, PF2eVec origin)
    {
        var props = new List<PropSite>();
        if (scene.Props is not { } marks) return props;
        foreach (var child in marks.GetChildren())
            if (child is PropMark mark)
            {
                var tile = TileOf(scene, mark, layout, origin);
                props.Add(new PropSite(new Vector2I(tile.x, tile.y), (PropKind)mark.Kind, mark.Side, mark.Detail));
            }
        return props;
    }

    private static List<ScreenRoamerData> ReadRoamers(ScreenScene scene, MapLayout layout, PF2eVec origin)
    {
        var roamers = new List<ScreenRoamerData>();
        if (scene.Roamers is not { } marks) return roamers;
        foreach (var child in marks.GetChildren())
            if (child is RoamerMark mark)
            {
                var tile = TileOf(scene, mark, layout, origin);
                if (layout.GetTile(tile.x, tile.y) is not (TileRole.Ground or TileRole.Bridge or TileRole.DifficultTerrain))
                    throw new InvalidOperationException(
                        $"Screen '{scene.ScreenId}': roamer '{mark.Name}' at {tile} does not stand on floor.");
                roamers.Add(new ScreenRoamerData(mark.Name, tile, RoamerTables.Name(mark.Table), mark.Range));
            }
        return roamers;
    }

    /// <summary>Unit steps for a <see cref="PackMark.Facing"/> of 0 to 3: north, east, south, west.</summary>
    private static readonly PF2eVec[] FaceSteps = { new(0, -1), new(1, 0), new(0, 1), new(-1, 0) };

    private static List<ScreenPackData> ReadPacks(ScreenScene scene, MapLayout layout, PF2eVec origin, List<ScreenSpotData> spots)
    {
        var packs = new List<ScreenPackData>();
        if (scene.Packs is not { } marks) return packs;
        foreach (var child in marks.GetChildren())
            if (child is PackMark mark)
            {
                var tile = TileOf(scene, mark, layout, origin);
                if (layout.GetTile(tile.x, tile.y) is not (TileRole.Ground or TileRole.Bridge or TileRole.DifficultTerrain))
                    throw new InvalidOperationException(
                        $"Screen '{scene.ScreenId}': pack '{mark.Name}' at {tile} does not stand on floor.");
                if (PrologueBestiary.Find(mark.Creature) == null)
                    throw new InvalidOperationException(
                        $"Screen '{scene.ScreenId}': pack '{mark.Name}' shows '{mark.Creature}', which is no Prologue creature.");
                if (!spots.Any(s => s.Id == mark.Spot))
                    throw new InvalidOperationException(
                        $"Screen '{scene.ScreenId}': pack '{mark.Name}' belongs to spot '{mark.Spot}', which it does not have.");
                var facing = mark.Facing >= 0 && mark.Facing < FaceSteps.Length ? FaceSteps[mark.Facing] : new PF2eVec(0, 0);
                var grates = mark.GrateOffset == Vector2I.Zero ? new List<PF2eVec>()
                    : mark.MoreGrates.Prepend(mark.GrateOffset).Select(o => new PF2eVec(tile.x + o.X, tile.y + o.Y)).ToList();
                foreach (var g in grates.Where(g => !layout.IsInBounds(g.x, g.y)))
                    throw new InvalidOperationException($"Screen '{scene.ScreenId}': pack '{mark.Name}' comes from {g}, off the screen.");
                packs.Add(new ScreenPackData(mark.Name, tile, mark.Creature, mark.Spot, facing, grates, mark.Mode));
            }
        return packs;
    }

    private static List<AuthoredTorch> ReadTorches(ScreenScene scene, MapLayout layout, PF2eVec origin)
    {
        var torches = new List<AuthoredTorch>();
        if (scene.Torches is not { } marks) return torches;
        foreach (var child in marks.GetChildren())
            if (child is TorchMark mark)
            {
                var tile = TileOf(scene, mark, layout, origin);
                torches.Add(new AuthoredTorch(new Vector2I(tile.x, tile.y), mark.Face, mark.Height));
            }
        return torches;
    }

    /// <summary>The layout tile under a marker, from its position relative to the screen root.</summary>
    private static PF2eVec TileOf(ScreenScene scene, Node3D marker, MapLayout layout, PF2eVec origin,
        Vector3 offset = default)
    {
        var position = marker.Position + offset;
        for (var parent = marker.GetParent(); parent != null && parent != scene; parent = parent.GetParent())
            if (parent is Node3D node) position = node.Transform * position;

        var tile = new PF2eVec(Mathf.FloorToInt(position.X) - origin.x, Mathf.FloorToInt(position.Z) - origin.y);
        if (!layout.IsInBounds(tile.x, tile.y))
            throw new InvalidOperationException(
                $"Screen '{scene.ScreenId}': '{marker.Name}' at {position} is outside the painted cells.");
        return tile;
    }
}
