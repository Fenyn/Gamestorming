using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Grid;
using PF2e.MapGen;
using PF2e.MapGen.Biomes;
using Ungilded.Autoload;
using Ungilded.Content;
using Ungilded.Look;
using Ungilded.Terrain;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Builds a field screen in code and checks <see cref="GridMapLayoutReader"/> and the
/// <see cref="ScreenScene"/> build: a 6x4 room painted from cell (3, 0, 2) with a wall ring, a
/// channel, a pillar, sludge, a bridge, a ramp one level up facing east, and an exit.
/// </summary>
public partial class ScreenReaderSpike : SpikeBase
{
    [Export] public PackedScene? StageScene { get; set; }

    private static readonly Vector3I Origin = new(3, 0, 2);
    private const int Width = 6;
    private const int Height = 4;
    private const int RampLevel = 1;

    private static readonly PF2eVec ChannelTile = new(1, 1);
    private static readonly PF2eVec PillarTile = new(2, 1);
    private static readonly PF2eVec FloorTile = new(3, 1);
    private static readonly PF2eVec ExitTile = new(4, 1);
    private static readonly PF2eVec SludgeTile = new(1, 2);
    private static readonly PF2eVec BridgeTile = new(2, 2);
    private static readonly PF2eVec RampTile = new(3, 2);
    private static readonly PF2eVec WallTile = new(0, 0);

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (StageScene == null)
        {
            Check("spike scene wires StageScene", false);
            return;
        }

        var screen = BuildScreen(StageScene);
        AddChild(screen);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);

        var def = GridMapLayoutReader.Read(screen);
        var layout = def.Layout;
        var biome = MapGenRegistry.GetBiome(SewerBoard.BiomeId);

        Check($"layout is {Width}x{Height} (got {def.Width}x{def.Height})", def.Width == Width && def.Height == Height);
        Check($"origin is cell ({Origin.X}, {Origin.Z}) (got {def.Origin.x}, {def.Origin.y})",
            def.Origin.x == Origin.X && def.Origin.y == Origin.Z);
        Check("layout name and seed come from the screen", layout.Name == screen.ScreenId && layout.Seed == screen.Seed);

        CheckTile(layout, "wall", WallTile, TileRole.Wall, TileCornerHeights.Flat(biome.WallHeight));
        CheckTile(layout, "floor", FloorTile, TileRole.Ground, TileCornerHeights.Flat(0));
        CheckTile(layout, "pillar", PillarTile, TileRole.Wall, TileCornerHeights.Flat(SewerBoard.PillarHeightUnits));
        CheckTile(layout, "channel", ChannelTile, TileRole.Water, TileCornerHeights.Flat(-ScreenPalette.ChannelRecessUnits));
        CheckTile(layout, "sludge", SludgeTile, TileRole.DifficultTerrain, TileCornerHeights.Flat(0));
        CheckTile(layout, "bridge", BridgeTile, TileRole.Bridge, TileCornerHeights.Flat(0));

        int low = RampLevel * ScreenPalette.CornerUnitsPerLevel, high = low + ScreenPalette.RampRiseUnits;
        CheckTile(layout, "ramp", RampTile, TileRole.Ground,
            new TileCornerHeights { NW = low, SW = low, NE = high, SE = high });

        Check("sludge is difficult terrain",
            layout.GetTerrainDifficulty(SludgeTile.x, SludgeTile.y) == TerrainDifficulty.Difficult);
        Check("channel surface is water", layout.GetSurface(ChannelTile.x, ChannelTile.y) == SurfaceType.Water);

        Check($"one exit read (got {def.Exits.Count})", def.Exits.Count == 1);
        if (def.Exits.Count == 1)
        {
            var exit = def.Exits[0];
            Check($"exit A is on tile ({ExitTile.x}, {ExitTile.y}) (got {exit.Tile.x}, {exit.Tile.y})",
                exit.Id == "A" && exit.Tile.x == ExitTile.x && exit.Tile.y == ExitTile.y);
        }

        CheckRuntimeBuild(screen);
        CheckEmptyTarget(screen);

        var stage = screen.Stage!;
        string firstBuild = ChildSummary(stage);
        stage.Build(def.Layout, def.BiomeId, def.Width, def.Height, def.Halo);
        string secondBuild = ChildSummary(stage);
        Check($"a second build has the same stage children ({secondBuild})", secondBuild == firstBuild);
        float scale = stage.HeightMap.HeightScale;
        float centre = stage.HeightMap.CenterY(RampTile);
        Check($"ramp centre {centre:F3} m is between {low * scale:F3} and {high * scale:F3}",
            centre > low * scale && centre < high * scale);

        var exitWorld = screen.TileCentre(ExitTile);
        Check($"exit tile centre {exitWorld} is over cell ({Origin.X + ExitTile.x}, {Origin.Z + ExitTile.y})",
            Mathf.IsEqualApprox(exitWorld.X, Origin.X + ExitTile.x + 0.5f)
            && Mathf.IsEqualApprox(exitWorld.Z, Origin.Z + ExitTile.y + 0.5f));
        CheckNoBuiltNodeOwned(screen, stage);
        CheckClear(stage);

        var east = screen.Cells.GetBasisWithOrthogonalIndex(ScreenPalette.RampHighEast) * Vector3.Forward;
        GD.Print($"  [info] orientation {ScreenPalette.RampHighEast} turns local -Z to {east.Round()}");

        screen.QueueFree();
    }

    /// <summary>An exit with no target is an error at read time, not a way out of the field.</summary>
    private void CheckEmptyTarget(ScreenScene screen)
    {
        var exit = (ScreenExit)screen.Exits.GetChild(0);
        string target = exit.TargetScreen;
        exit.TargetScreen = "";
        string message = "";
        try
        {
            GridMapLayoutReader.Read(screen);
        }
        catch (System.InvalidOperationException e)
        {
            message = e.Message;
        }
        exit.TargetScreen = target;
        Check($"an exit with no target fails the read ({message})", message.Contains("no target"));
    }

    private void CheckRuntimeBuild(ScreenScene screen)
    {
        Check("runtime _Ready hid the cells", !screen.Cells.Visible);
        Check("runtime _Ready built the stage", screen.Stage?.Layout != null);
        Check("stage moved to the cell origin",
            screen.Stage?.Position == new Vector3(Origin.X, 0f, Origin.Z));
    }

    /// <summary>After Clear the stage keeps only the nodes it reuses across builds, and the look's
    /// dressing holds no props.</summary>
    private void CheckClear(TerrainStage stage)
    {
        stage.Clear();
        int leaked = 0;
        foreach (var child in stage.GetChildren())
            if (child is not (Backdrop or TreeFader or TerrainCutaway or LookScene)) leaked++;
        Check($"Clear leaves only the reused stage nodes ({ChildSummary(stage)})", leaked == 0);
        Check("Clear empties the look's dressing", stage.Look?.Dressing?.GetChildCount() is null or 0);
    }

    /// <summary>The stage's direct children as "Type:count" pairs, in a stable order.</summary>
    private static string ChildSummary(Node stage) => string.Join(" ", stage.GetChildren()
        .GroupBy(child => child.GetType().Name)
        .OrderBy(group => group.Key)
        .Select(group => $"{group.Key}:{group.Count()}"));

    /// <summary>A node owned by the screen root would save into the screen's .tscn.</summary>
    private void CheckNoBuiltNodeOwned(ScreenScene screen, Node stage)
    {
        int owned = 0;
        foreach (var node in stage.FindChildren("*", "", true, false))
            if (node.Owner == screen) owned++;
        Check($"no built stage node is owned by the screen ({owned})", owned == 0);
    }

    private void CheckTile(MapLayout layout, string label, PF2eVec tile, TileRole role, TileCornerHeights corners)
    {
        var got = layout.GetCornerHeights(tile.x, tile.y);
        Check($"{label} at ({tile.x}, {tile.y}): {layout.GetTile(tile.x, tile.y)} NW{got.NW} NE{got.NE} SE{got.SE} SW{got.SW}",
            layout.GetTile(tile.x, tile.y) == role
            && got.NW == corners.NW && got.NE == corners.NE && got.SE == corners.SE && got.SW == corners.SW);
    }

    private static ScreenScene BuildScreen(PackedScene stageScene)
    {
        var screen = new ScreenScene { Name = "SpikeScreen", ScreenId = "spike_screen", BiomeId = SewerBoard.BiomeId, Seed = 7, StartExit = "A" };

        var cells = new GridMap { Name = "Cells", CellSize = new Vector3(1f, 0.25f, 1f) };
        for (int y = 0; y < Height; y++)
            for (int x = 0; x < Width; x++)
            {
                bool ring = x == 0 || y == 0 || x == Width - 1 || y == Height - 1;
                cells.SetCellItem(Cell(x, y, 0), ring ? ScreenPalette.Wall : ScreenPalette.Floor);
            }
        cells.SetCellItem(Cell(ChannelTile, 0), ScreenPalette.Channel);
        cells.SetCellItem(Cell(PillarTile, 0), ScreenPalette.Pillar);
        cells.SetCellItem(Cell(SludgeTile, 0), ScreenPalette.Sludge);
        cells.SetCellItem(Cell(BridgeTile, 0), ScreenPalette.Bridge);
        cells.SetCellItem(Cell(RampTile, RampLevel), ScreenPalette.Ramp, ScreenPalette.RampHighEast);

        var exits = new Node3D { Name = "Exits" };
        var exit = new ScreenExit
        {
            Name = "A",
            Id = "A",
            TargetScreen = ScreenExit.LeaveTarget,
            Position = new Vector3(Origin.X + ExitTile.x + 0.5f, 0f, Origin.Z + ExitTile.y + 0.5f),
        };
        exits.AddChild(exit);

        var stage = stageScene.Instantiate<Node3D>();
        stage.Name = "Stage";

        foreach (var child in new Node[] { cells, stage, exits, new Node3D { Name = "Spots" } })
        {
            screen.AddChild(child);
            child.Owner = screen;
            child.UniqueNameInOwner = true;
        }
        return screen;
    }

    /// <summary>The cell of layout tile (x, y) at <paramref name="level"/>. The ramp stands on a
    /// floor cell, so its column also checks that the highest cell wins.</summary>
    private static Vector3I Cell(int x, int y, int level) => new(Origin.X + x, Origin.Y + level, Origin.Z + y);

    private static Vector3I Cell(PF2eVec tile, int level) => Cell(tile.x, tile.y, level);
}
