using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Data;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The water a sluice lever moves. The painted layout is the drained room: a climb down in a sunken
/// basin, open to a stretch of channel that lies lower than the rest. While the climb is shut, a
/// <see cref="FieldFlood"/> stands over the basin and that stretch, level with the screen's highest
/// channel. It falls the first time the leader comes near after the lever is pulled. On the lever's
/// own screen a <see cref="FieldSluice"/> holds the high channel back from the low one; the pull
/// lifts it and the low channel fills.
/// </summary>
public partial class FieldSegment
{
    /// <summary>A sheet of water: the flood over a shut climb, and the fill on the lever's screen.</summary>
    [Export] public PackedScene? FloodScene { get; set; }

    [Export] public PackedScene? SluiceScene { get; set; }

    /// <summary>Water falling over the lip where a drained channel meets one that stayed high.</summary>
    [Export] public PackedScene? SpillScene { get; set; }

    /// <summary>Material of the stain on a basin's walls (<see cref="FieldTide"/>).</summary>
    [Export] public Material? TideMaterial { get; set; }

    /// <summary>A length of the same water with no splash, stacked down to the last spill of a long fall.</summary>
    [Export] public PackedScene? SpillFallScene { get; set; }

    /// <summary>Metres one length covers.</summary>
    [Export] public float SpillMetres { get; set; } = 0.5f;

    [Export] public float DrainSeconds { get; set; } = 2.2f;
    [Export] public float FillSeconds { get; set; } = 1.8f;

    /// <summary>How near the climb the leader is when its opened flood starts to fall, metres.</summary>
    [Export] public float DrainNearMetres { get; set; } = 5.5f;

    /// <summary>Metres a sheet stands off the painted water it covers, so the two never share a plane.</summary>
    private const float SheetGap = 0.01f;

    /// <summary>Metres a wave dips the surface, at most (terrain_water.gdshader's wave_amplitude), so a
    /// falling sheet ends above the floor it would cut through.</summary>
    private const float WaveDip = 0.12f;

    /// <summary>The floods standing on climbs of the built floor, by screen and exit id.</summary>
    public IReadOnlyDictionary<(string Screen, string Exit), FieldFlood> Floods => _floods;

    /// <summary>The sluice boards of the built floor.</summary>
    public IReadOnlyList<FieldSluice> Sluices => _sluices;

    /// <summary>The falls standing where a drained channel meets a high one.</summary>
    public IReadOnlyList<Node3D> Spills => _spills;

    private readonly Dictionary<(string Screen, string Exit), FieldFlood> _floods = new();
    private readonly List<FieldSluice> _sluices = new();
    private readonly List<Node3D> _spills = new();
    private readonly List<Node> _waterNodes = new();

    private static int Low(MapLayout layout, PF2eVec tile)
    {
        var c = layout.GetCornerHeights(tile.x, tile.y);
        return Mathf.RoundToInt(Mathf.Min(Mathf.Min(c.NW, c.NE), Mathf.Min(c.SW, c.SE)));
    }

    /// <summary>The highest channel surface of a screen, corner units, or null without a channel.</summary>
    private static int? HighWater(MapLayout layout) =>
        Tiles(layout).Where(t => layout.GetTile(t.x, t.y) == TileRole.Water).Select(t => (int?)Low(layout, t)).Max();

    private static IEnumerable<PF2eVec> Tiles(MapLayout layout) =>
        from y in Enumerable.Range(0, layout.Height) from x in Enumerable.Range(0, layout.Width) select new PF2eVec(x, y);

    /// <summary>The basin of a gated climb: the open tiles joined to it that lie below the screen's
    /// high water. Empty when the climb stands on dry level floor.</summary>
    public static HashSet<PF2eVec> Basin(MapLayout layout, PF2eVec climb)
    {
        var basin = new HashSet<PF2eVec>();
        if (HighWater(layout) is not { } high || Low(layout, climb) >= high) return basin;
        var queue = new Queue<PF2eVec>(new[] { climb });
        basin.Add(climb);
        while (queue.Count > 0)
        {
            var at = queue.Dequeue();
            foreach (var step in FloorPlan.Sides)
            {
                var next = new PF2eVec(at.x + step.x, at.y + step.y);
                if (layout.IsInBounds(next.x, next.y) && IsOpen(layout, next) && Low(layout, next) < high && basin.Add(next))
                    queue.Enqueue(next);
            }
        }
        return basin;
    }

    private float WaterY(int corner) => corner * Stage.HeightMap.HeightScale + Stage.Position.Y;

    private Material WaterMaterial()
    {
        MapThemes.TryGet(Biome(), out var theme);
        var water = (Material)MapMaterials.Water(theme.TopColor(SurfaceType.Water), theme.Style(SurfaceType.Water)?.FlowTexture, field: true).Duplicate();
        // Over the stains, slime and grid lines of the floor it covers, which blend as it does.
        water.RenderPriority = 2;
        return water;
    }

    private FieldFlood? AddSheet(string id, IEnumerable<PF2eVec> tiles, IEnumerable<PF2eVec> blocked, float y)
    {
        if (FloodScene?.Instantiate() is not FieldFlood sheet) return null;
        RoomLayer.AddChild(sheet);
        _waterNodes.Add(sheet);
        // The terrain mesh's own origin: the water shader's wave runs on mesh coordinates, so a sheet
        // built from any other would ride out of step with the channel beside it.
        var origin = Stage.MeshOrigin;
        sheet.GlobalPosition = (Stage.Position + origin) with { Y = y };
        sheet.Build(tiles.Select(OnStage), blocked.Select(OnStage), WaterMaterial());
        return sheet;
        Vector2I OnStage(PF2eVec tile) => Plan.Merged(Plan.Global(id, tile)) is var m
            ? new Vector2I(m.x - Mathf.RoundToInt(origin.X), m.y - Mathf.RoundToInt(origin.Z)) : default;
    }

    /// <summary>Water over every edge where the drained basin's channel lies below a high one.</summary>
    private void AddSpills(string id, ScreenDefinition def, ScreenExitData exit)
    {
        if (HighWater(def.Layout) is not { } high) return;
        foreach (var tile in Basin(def.Layout, exit.Tile).Where(t => def.Layout.GetTile(t.x, t.y) == TileRole.Water))
            foreach (var step in FloorPlan.Sides)
            {
                var next = new PF2eVec(tile.x + step.x, tile.y + step.y);
                if (!def.Layout.IsInBounds(next.x, next.y) || def.Layout.GetTile(next.x, next.y) != TileRole.Water
                    || Low(def.Layout, next) < high || SpillScene == null) continue;
                var spill = new Node3D { Name = "Spill" };
                RoomLayer.AddChild(spill);
                _waterNodes.Add(spill);
                _spills.Add(spill);
                var at = TileCentre(id, tile) with { Y = WaterY(high) };
                spill.GlobalPosition = at + new Vector3(step.x, 0f, step.y) * 0.5f;
                spill.LookAt(at, Vector3.Up);
                float drop = WaterY(high) - WaterY(Low(def.Layout, tile));
                for (float down = 0f; down < drop - SpillMetres * 0.5f; down += SpillMetres)
                {
                    var part = (down + SpillMetres * 1.5f < drop ? SpillFallScene ?? SpillScene : SpillScene).Instantiate<Node3D>();
                    part.Position = Vector3.Down * down;
                    spill.AddChild(part);
                }
            }
    }

    /// <summary>Stain the walls of a basin up to the water it held.</summary>
    private void AddTide(string id, ScreenDefinition def, ScreenExitData exit)
    {
        var basin = Basin(def.Layout, exit.Tile);
        if (basin.Count == 0 || FieldTide.Build(def.Layout, basin, HighWater(def.Layout)!.Value, Stage.HeightMap.HeightScale) is not { } mesh) return;
        var stain = new MeshInstance3D { Name = "Tide", Mesh = mesh, MaterialOverride = TideMaterial, CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
        RoomLayer.AddChild(stain);
        _waterNodes.Add(stain);
        var corner = TileCentre(id, new PF2eVec(0, 0));
        stain.GlobalPosition = new Vector3(corner.X - 0.5f, Stage.Position.Y, corner.Z - 0.5f);
    }

    private void AddFlood(string id, ScreenDefinition def, ScreenExitData exit)
    {
        var basin = Basin(def.Layout, exit.Tile);
        if (basin.Count == 0)
        {
            GD.PushError($"[FieldSegment] {id}:{exit.Id} is shut by water but does not stand below its screen's channel.");
            return;
        }
        var flood = AddSheet(id, basin, basin.Where(t => def.Layout.GetTile(t.x, t.y) != TileRole.Water),
            WaterY(HighWater(def.Layout)!.Value) - SheetGap);
        if (flood == null) return;
        flood.Leader = _leader;
        flood.Bumped += _ =>
        {
            if (!Blocked && IsGated(id, exit.Id)) RefuseGate(id, exit.Id, ExitCentre(id, exit.Id) with { Y = flood.GlobalPosition.Y });
        };
        _floods[(id, exit.Id)] = flood;
    }

    /// <summary>Let an opened flood fall once the leader is near enough to watch it.</summary>
    private void DrainSeenFloods()
    {
        if (_floods.Count == 0 || _leader == null || Blocked) return;
        foreach (var at in _floods.Keys.Where(at => at.Screen == ActiveScreen && !IsGated(at.Screen, at.Exit)).ToList())
        {
            var off = ExitCentre(at.Screen, at.Exit) - _leader.GlobalPosition;
            if (new Vector2(off.X, off.Z).Length() > DrainNearMetres) continue;
            var layout = Plan.Screens[at.Screen].Layout;
            float bottom = WaterY(Basin(layout, Plan.Screens[at.Screen].Exits.First(e => e.Id == at.Exit).Tile).Min(t => Low(layout, t)));
            _floods[at].Drain(bottom + WaveDip, DrainSeconds);
            _waterNodes.Remove(_floods[at]);
            _floods.Remove(at);
            State.DrainedExits.Add(at);
            AddSpills(at.Screen, Plan.Screens[at.Screen], Plan.Screens[at.Screen].Exits.First(e => e.Id == at.Exit));
            CutWhenDry();
        }
    }

    /// <summary>The party comes up or down through a climb: it is open and dry from now on.</summary>
    private void PassThrough(string screen, string exitId)
    {
        if (Definitions.First(d => d.Layout.Name == screen).Exits.FirstOrDefault(e => e.Id == exitId).GateSpot == null) return;
        State.UnlockedExits.Add((screen, exitId));
        State.DrainedExits.Add((screen, exitId));
    }

    /// <summary>Stand the boards on every screen that has a sluice lever, open where it was pulled.</summary>
    private void WireSluices()
    {
        foreach (var spot in _spots.Where(WorksGate))
        {
            var layout = Plan.Screens[spot.ScreenId].Layout;
            if (HighWater(layout) is not { } high) continue;
            foreach (var tile in LowChannel(layout, high))
                foreach (var step in FloorPlan.Sides)
                {
                    var next = new PF2eVec(tile.x + step.x, tile.y + step.y);
                    if (layout.IsInBounds(next.x, next.y) && layout.GetTile(next.x, next.y) == TileRole.Bridge)
                        AddSluice(spot.ScreenId, tile, step, WaterY(high));
                }
            if (State.PlayedSpots.Contains((spot.ScreenId, spot.Id))) OpenSluice(spot, 0f);
        }
    }

    private static List<PF2eVec> LowChannel(MapLayout layout, int high) =>
        Tiles(layout).Where(t => layout.GetTile(t.x, t.y) == TileRole.Water && Low(layout, t) < high).ToList();

    private void AddSluice(string id, PF2eVec tile, PF2eVec toward, float high)
    {
        if (SluiceScene?.Instantiate() is not FieldSluice sluice) return;
        RoomLayer.AddChild(sluice);
        _waterNodes.Add(sluice);
        _sluices.Add(sluice);
        var at = TileCentre(id, tile) with { Y = high };
        sluice.GlobalPosition = at + new Vector3(toward.x, 0f, toward.y) * 0.5f;
        sluice.LookAt(at, Vector3.Up);
        sluice.SetWater(WaterMaterial());
    }

    /// <summary>Lift the boards and fill the low channel to the high one's level.</summary>
    private void OpenSluice(StorySpot spot, float seconds)
    {
        var layout = Plan.Screens[spot.ScreenId].Layout;
        if (HighWater(layout) is not { } high || _sluices.Count == 0) return;
        foreach (var sluice in _sluices) sluice.Open(seconds);
        var low = LowChannel(layout, high);
        float top = WaterY(high) - SheetGap;
        float from = seconds > 0f ? WaterY(low.Min(t => Low(layout, t))) + SheetGap : top;
        var sheet = AddSheet(spot.ScreenId, low, System.Array.Empty<PF2eVec>(), from);
        if (seconds > 0f) sheet?.Fill(top, seconds);
    }

    private void FreeWater()
    {
        foreach (var node in _waterNodes.Where(IsInstanceValid)) node.QueueFree();
        _waterNodes.Clear();
        _floods.Clear();
        _sluices.Clear();
        _spills.Clear();
    }
}
