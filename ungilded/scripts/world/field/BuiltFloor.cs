using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>The one floor of a <see cref="FieldSegment"/> that is built now: its plan, its screen nodes and their exits and spots.
/// The <see cref="FloorBuilder"/> fills it and empties it. A feature keeps its own state and does not add it here.</summary>
public sealed class BuiltFloor
{
    private readonly FieldInputs _inputs;
    private readonly Dictionary<string, ScreenScene> _screens = new();
    private readonly Dictionary<string, Rect2> _roomRects = new();
    private readonly List<StorySpot> _spots = new();
    private readonly Dictionary<ScreenExit, string> _exitScreen = new();
    private readonly Dictionary<(string Screen, string Exit), ScreenExit> _exitNodes = new();
    private readonly Dictionary<(string Screen, string Exit), SegmentLink> _links = new();

    internal BuiltFloor(FieldInputs inputs) => _inputs = inputs;

    /// <summary>The plan of the floor. It stays readable after a teardown, until the next build.</summary>
    public FloorPlan Plan { get; private set; } = null!;

    /// <summary>The floor of the whole segment, in world coordinates. Null until the first terrain is built.</summary>
    public FieldGround Ground { get; internal set; } = null!;

    /// <summary>The lit room, or "" while no floor is built.</summary>
    public string ActiveScreen { get; internal set; } = "";

    /// <summary>The floor's screen nodes by id.</summary>
    public IReadOnlyDictionary<string, ScreenScene> Screens => _screens;

    /// <summary>Each room's rect in world metres on the ground plane (x, z).</summary>
    public IReadOnlyDictionary<string, Rect2> RoomRects => _roomRects;

    /// <summary>The story spots, with the reach of each person who can be talked to.</summary>
    public IReadOnlyList<StorySpot> Spots => _spots;

    /// <summary>The screen each exit node belongs to.</summary>
    public IReadOnlyDictionary<ScreenExit, string> ExitScreen => _exitScreen;

    public IReadOnlyDictionary<(string Screen, string Exit), ScreenExit> ExitNodes => _exitNodes;

    /// <summary>Where each exit leads. An exit whose map is not made yet has none.</summary>
    public IReadOnlyDictionary<(string Screen, string Exit), SegmentLink> Links => _links;

    internal void Begin(FloorPlan plan)
    {
        Plan = plan;
        foreach (var link in plan.Links) _links[(link.FromScreen, link.FromExit)] = link;
    }

    internal void Add(string id, ScreenScene screen) => _screens[id] = screen;

    internal void SetRoomRect(string id, Rect2 rect) => _roomRects[id] = rect;

    internal void Add(string screen, ScreenExit exit)
    {
        _exitScreen[exit] = screen;
        _exitNodes[(screen, exit.Id)] = exit;
    }

    internal void Add(StorySpot spot) => _spots.Add(spot);

    internal void Remove(StorySpot spot) => _spots.Remove(spot);

    /// <summary>Forget the exits and spots, before the screens that hold them are freed.</summary>
    internal void ForgetAreas()
    {
        _exitScreen.Clear();
        _exitNodes.Clear();
        _links.Clear();
        _spots.Clear();
        _roomRects.Clear();
    }

    internal void ForgetScreens() => _screens.Clear();

    /// <summary>World centre of a screen's layout tile on this floor, standing on the built terrain.</summary>
    public Vector3 TileCentre(string screenId, PF2eVec tile) => WorldCentre(Plan.Global(screenId, tile));

    /// <summary>World centre of an exit's tile on this floor.</summary>
    public Vector3 ExitCentre(string screenId, string exitId) =>
        TileCentre(screenId, Plan.Screens[screenId].Exits.First(exit => exit.Id == exitId).Tile);

    internal Vector3 WorldCentre(PF2eVec global) =>
        GridSpace.GridToWorld(Plan.Merged(global), _inputs.Stage.HeightMap) + _inputs.Stage.Position;

    /// <summary>True for a global tile of floor that <paramref name="screen"/> painted.</summary>
    internal bool OpenFor(string screen, PF2eVec global)
    {
        var merged = Plan.Merged(global);
        return Plan.Layout.IsInBounds(merged.x, merged.y) && Plan.IsFloor(global) && Plan.RoomAt(global) == screen
            && _inputs.MadeRooms?.CanStand(screen, merged) != false;
    }

    /// <summary>The nodes of a group in the landmark scenes of the floor, with the map each stands on.</summary>
    internal IEnumerable<(string Screen, T Node)> OnMaps<T>(StringName groupName) where T : Node =>
        from node in _inputs.Stage.GetTree().GetNodesInGroup(groupName).OfType<T>()
        from screen in _screens
        where screen.Value.IsAncestorOf(node)
        select (screen.Key, node);

    internal string Biome()
    {
        var biomes = Plan.Screens.Values.Select(def => def.BiomeId).Distinct().ToList();
        if (biomes.Count != 1)
            throw new InvalidOperationException($"Floor {Plan.Floor} screens disagree on biome: {string.Join(", ", biomes)}.");
        return biomes[0];
    }
}
