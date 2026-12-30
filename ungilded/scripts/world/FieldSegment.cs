using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Look;
using Ungilded.Story;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// A field: several screens on one or more floors (contract: <c>engineering/screens.md</c>,
/// "Segments" and "Floors"). <see cref="WorldPlan"/> places every floor; the segment builds one floor
/// at a time. That floor's screen scenes are hosted under %Rooms without their own stages, and %Stage
/// builds the floor's merged layout once, with the gaps between rooms filled with rock
/// (<see cref="SegmentVoidFill"/>). Global tile (x, y) spans world x..x+1, z..z+1 on every floor, so
/// %Stage stands at the floor's origin. A climb to another floor frees this floor and builds that one
/// (<see cref="FloorTransition"/>). The room that holds the leader's tile is lit. The floor's
/// roamers stand under %Roamers (FieldSegment.Roamers.cs).
/// </summary>
public partial class FieldSegment : Node3D
{
    [Export] public PackedScene[] Screens { get; set; } = Array.Empty<PackedScene>();

    /// <summary>Global tile of each screen's layout tile (0, 0), index for index with
    /// <see cref="Screens"/>. A screen past the end of this list is auto-placed with a warning. Each
    /// screen's floor comes from its own <see cref="ScreenScene.Floor"/>.</summary>
    [Export] public Godot.Collections.Array<Vector2I> Offsets { get; set; } = new();

    /// <summary>The wall a climb's ladder leans on, by "screen:exit": 0 north, 1 east, 2 south, 3 west. A
    /// climb not named takes the first wall beside it.</summary>
    [Export] public Godot.Collections.Dictionary<string, int> ClimbWalls { get; set; } = new();

    [Export] public string StartScreen { get; set; } = "";

    [Export] public string StartExit { get; set; } = "";

    /// <summary>Seconds the fade takes to go down, and again to come up, on a jump or a climb.</summary>
    [Export] public float JumpDipSeconds { get; set; } = 0.25f;

    /// <summary>Collision layers of the party bodies; the exits and spots watch these.</summary>
    [Export(PropertyHint.Layers3DPhysics)] public uint PartyLayers { get; set; }

    [Export] public PackedScene? WalkerScene { get; set; }

    [Export] public PackedScene? FollowerScene { get; set; }

    public TerrainStage Stage => GetNode<TerrainStage>("%Stage");

    public OrbitCameraRig Camera => GetNode<OrbitCameraRig>("%Camera");

    /// <summary>Parent of the current floor's screen nodes.</summary>
    public Node3D RoomLayer => GetNode<Node3D>("%Rooms");

    private Node3D Party => GetNode<Node3D>("%Party");

    internal FadeOverlay Fade => GetNode<FadeOverlay>("%Fade");

    /// <summary>Every floor of the field, set in <see cref="_Ready"/>.</summary>
    public WorldPlan World { get; private set; } = null!;

    /// <summary>The plan of the floor that is built.</summary>
    public FloorPlan Plan { get; private set; } = null!;

    /// <summary>The floor that is built.</summary>
    public int CurrentFloor => Plan.Floor;

    /// <summary>The current floor's screen nodes by id.</summary>
    public IReadOnlyDictionary<string, ScreenScene> ScreenNodes => _screens;

    /// <summary>Every screen's definition, in <see cref="Screens"/> order.</summary>
    public IReadOnlyList<ScreenDefinition> Definitions => _definitions;

    /// <summary>The body whose tile picks the lit room and which uses exits and spots. The spawn
    /// sets it to the walker; a host may set its own.</summary>
    public Node3D? Leader
    {
        get => _leader;
        set
        {
            _leader = value;
            foreach (var exit in _exitScreen.Keys) exit.Leader = value;
            foreach (var spot in _spots) spot.Leader = value;
            foreach (var roamer in _roamers) roamer.Leader = value;
            foreach (var gate in _gates.Concat(_stays)) gate.Leader = value;
            foreach (var mouth in _mouths) mouth.Leader = value;
        }
    }

    /// <summary>Screen id, spot id, kind, beat id.</summary>
    public event Action<string, string, StorySpotKind, string>? SpotTriggered;

    /// <summary>"screen:exit" of the exit that leaves the field.</summary>
    public event Action<string>? SegmentLeft;

    private readonly Dictionary<string, ScreenScene> _screens = new();
    private readonly Dictionary<string, PackedScene> _sceneOf = new();
    private readonly List<ScreenDefinition> _definitions = new();
    private readonly List<StorySpot> _spots = new();
    private Node3D? _leader;

    /// <summary>Set before the segment enters the tree to have the host run <see cref="Building"/>, as the intro
    /// does behind its pages. Until it is done the field has no party and answers nothing.</summary>
    public bool BuildsLater { get; set; }

    /// <summary>The build that <see cref="_Ready"/> starts: the start floor with the party on it.</summary>
    public StagedWork Building { get; private set; } = null!;

    public override void _Ready()
    {
        Building = new StagedWork(BuildSteps());
        if (!BuildsLater) Building.Finish();
    }

    private IEnumerable<Func<bool>?> BuildSteps()
    {
        foreach (var scene in Screens)
        {
            ReadScreen(scene);
            yield return null;
        }
        PlanWorld();
        foreach (var plan in World.Floors.Values)
        {
            foreach (var line in plan.AutoPlaced) GD.PushWarning(line);
            foreach (var line in plan.Pending) GD.Print($"[FieldSegment] floor {plan.Floor}: {line}");
        }

        AddCue();
        _transition = new FloorTransition(this);
        PassThrough(StartScreen, StartExit);
        yield return null;
        foreach (var step in FloorSteps(World.FloorOf[StartScreen])) yield return step;
        SetActiveRoom(StartScreen, false);
        yield return null;
        foreach (var step in SpawnParty()) yield return step;
        if (Leader == null) FrameWhole();
        if (GetTree().CurrentScene == this)
            GD.PushWarning("[FieldSegment] the field runs with no host: roamers chase and touch, but no fight runs and no beat plays. Run the title's Prologue or scenes/dev/field_play.tscn for those.");
    }

    private void PlanWorld()
    {
        var authored = new Dictionary<string, PF2eVec>();
        if (MadeRooms != null)
        {
            _definitions.Clear();
            _definitions.AddRange(MadeRooms.Definitions);
            foreach (var room in _definitions) authored[room.Layout.Name] = new PF2eVec(0, 0);
        }
        for (int i = 0; i < _definitions.Count && i < Offsets.Count; i++)
            authored[_definitions[i].Layout.Name] = new PF2eVec(Offsets[i].X, Offsets[i].Y);
        World = WorldPlan.Build(_definitions, authored, StartScreen);
    }

    /// <summary>Stop following and frame the whole floor.</summary>
    public void FrameWhole()
    {
        var layout = Plan.Layout;
        Camera.Unfollow();
        Camera.FrameBoard(GridSpace.BoardCenter(layout.Width, layout.Height, Stage.HeightMap) + Stage.Position,
            layout.Width, layout.Height);
    }

    public override void _Process(double delta)
    {
        KeepOpenLantern();
        KeepRuns();
        KeepPictureWaits(delta);
        KeepFeet(delta);
        PassDay(delta);
        KeepMarks(delta);
        if (_leader == null) return;
        KeepTints();
        if (!_moving) LookAtTalk();
        if (_moving)
        {
            // Behind the black after a door, so that nothing fades once the picture is back.
            FadeOverhead(delta);
            KeepHouses();
            return;
        }
        Stage.Cutaway?.SetFigures(Figures().Concat(PackFigures()), Figures().Count());
        KeepPartyInView();
        FadeOverhead(delta);
        KeepHouses();
        var room = Plan.RoomAt(GridSpace.WorldToGrid(_leader.GlobalPosition));
        if (room != null && room != ActiveScreen) SetActiveRoom(room, true);
        else if (!_everyRoom) CutForSight(arrive: false, delta);
        LiftCovers(delta);
        ReportNearRoamer();
        DrainSeenFloods();
        if (!Blocked) CueStanding();
    }

    /// <summary>Where the party stands, for the cutaway to keep in view: the leader, the walker and
    /// the follower, each once.</summary>
    private IEnumerable<Vector3> Figures()
    {
        if (_leader != null) yield return _leader.GlobalPosition;
        if (Walker != null && Walker != _leader) yield return Walker.GlobalPosition;
        foreach (var follower in _followers) yield return follower.GlobalPosition;
    }

    /// <summary>World centre of a screen's layout tile on the current floor, standing on the built terrain.</summary>
    public Vector3 TileCentre(string screenId, PF2eVec tile) =>
        GridSpace.GridToWorld(Plan.Merged(Plan.Global(screenId, tile)), Stage.HeightMap) + Stage.Position;

    /// <summary>World centre of an exit's tile on the current floor.</summary>
    public Vector3 ExitCentre(string screenId, string exitId) =>
        TileCentre(screenId, Plan.Screens[screenId].Exits.First(exit => exit.Id == exitId).Tile);

    /// <summary>Instance a screen once to read its definition; only the built floor's screens
    /// stay in the tree.</summary>
    private void ReadScreen(PackedScene scene)
    {
        var screen = Host(scene);
        var def = GridMapLayoutReader.Read(screen);
        if (!PlainEdges.Contains(def.Layout.Name)) RoadEnds.Widen(def);
        _definitions.Add(def);
        _sceneOf[def.Layout.Name] = scene;
        RoomLayer.RemoveChild(screen);
        screen.QueueFree();
    }

    /// <summary>Take another painting of a map whose floor does not stand now. The party finds it when it comes back.</summary>
    internal void ReplaceScreen(PackedScene scene)
    {
        ReadScreen(scene);
        var made = _definitions[^1];
        _definitions.RemoveAt(_definitions.Count - 1);
        _definitions[_definitions.FindIndex(def => def.Layout.Name == made.Layout.Name)] = made;
        PlanWorld();
    }

    private ScreenScene Host(PackedScene scene) => Host(scene.Instantiate<ScreenScene>());

    private ScreenScene Host(ScreenScene screen)
    {
        screen.BuildsOwnStage = false;
        RoomLayer.AddChild(screen);
        return screen;
    }

    /// <summary>Host the floor's screens, build its terrain and wire its exits, spots and torches.
    /// The party, if any, takes the new floor's ground.</summary>
    internal void BuildFloor(int floor) => new StagedWork(FloorSteps(floor)).Finish();

    private IEnumerable<Func<bool>?> FloorSteps(int floor)
    {
        Plan = World.Floors[floor];
        RequestSprites();
        foreach (var id in Plan.Screens.Keys) _screens[id] = MadeRooms != null ? Host(MadeRooms.Scene(id)) : Host(_sceneOf[id]);
        PlaceScreens();

        var layout = Plan.Layout;
        Stage.Position = new Vector3(Plan.Origin.x, 0f, Plan.Origin.y);
        // A made room is drawn from its own layout, as a fight there draws it.
        bool made = MadeRooms != null;
        Stage.Walked = made ? layout : null;
        var render = made ? MadeRooms!.Shown(Plan.Screens.Keys.First()) : Plan.Screens.Keys.Any(OpenDrops.Contains) ? layout : SegmentVoidFill.Fill(layout);
        Stage.FieldDressing = !made;
        Stage.UsedFinds = made ? MadeRooms!.UsedFinds(Plan.Screens.Keys.First()) : Array.Empty<string>();
        Stage.TorchMode = made ? default : TorchMode.AuthoredOnly;
        Stage.FieldTorches = made ? null : MergedTorches();
        Stage.FieldAuthoredRooms = made ? null : AuthoredRooms();
        Stage.FieldProps = Plan.Screens
            .SelectMany(pair => FieldSites.Props(pair.Value, layout, tile => Plan.Merged(Plan.Global(pair.Key, tile)), State.Tutorial))
            .ToList();
        Stage.FieldClimbs = Plan.Links.Where(l => l.Kind == SegmentLinkKind.Climb)
            .Select(l => FieldSites.Climb(layout, Plan.Merged(Plan.ExitTile(l.FromScreen, l.FromExit)), Plan.Floor,
                World.FloorOf[l.ToScreen], Plan.Screens[l.FromScreen].Exits.First(e => e.Id == l.FromExit).Stairs,
                Plan.Screens[l.FromScreen].StartYaw, ClimbWalls.TryGetValue($"{l.FromScreen}:{l.FromExit}", out int side) ? side : null))
            .Concat(Plan.Screens.SelectMany(pair => FieldSites.StreetClimbs(pair.Value, layout, tile => Plan.Merged(Plan.Global(pair.Key, tile)))))
            .ToList();
        Stage.FieldBasins = Plan.Screens.SelectMany(pair => pair.Value.Exits.Where(e => e.GateSpot != null)
                .SelectMany(e => Basin(pair.Value.Layout, e.Tile)).Select(t => Plan.Merged(Plan.Global(pair.Key, t))))
            .Select(t => new Vector2I(t.x, t.y)).ToHashSet();
        Stage.FieldBareTiles = BareTiles();
        Stage.Neighbours = Neighbours();
        Stage.LookId = FloorLook();
        OpenDay();
        yield return null;
        foreach (var step in Stage.BuildSteps(render, Biome(), layout.Width, layout.Height, made || OpenAir.Is(Biome()) ? null : new HaloPlan { GroundFromEdge = true }))
            yield return step;
        PlaceLandmarks();
        KeepDustIn();
        PlaceRoadEnds();
        ShowNeighbourLandmarks();
        foreach (var step in FindRoomCuts()) yield return step;
        Ground = GroundOf(layout);
        Ground.AddFurniture(RoomLayer);
        if (Walker != null) Walker.Ground = Ground;
        foreach (var follower in _followers) follower.Ground = Ground;

        yield return null;
        WireExits();
        WireGates();
        yield return null;
        WireSpots();
        WireChests();
        WireTorches();
        SetPulledLevers();
        SetLooted();
        WireSluices();
        WireCovers();
        WirePeople();
        _tinted = null;
        WireOverhead();
        yield return null;
        foreach (var step in WirePacks()) yield return step;
        foreach (var step in WireRoamers()) yield return step;
        ApplyDim();
        _viewKept = Vector3.Inf;
        Leader = _leader;
        FreezeRoamers(Blocked);
        BuildSecretsAhead();
    }

    /// <summary>Free the built floor: its screen nodes, the stage's terrain and everything wired to
    /// them. The stage's reused nodes (look, backdrop, cutaway) stay and are re-set by the next build.</summary>
    internal void TearDownFloor()
    {
        _roomTween?.Kill();
        _roomTween = null;
        ForgetCue();
        DropSecrets();
        _deferredSpots.Clear();
        _exitScreen.Clear();
        _exitNodes.Clear();
        _links.Clear();
        _spots.Clear();
        _torchRooms.Clear();
        _rooms.Clear();
        FreeRoamers();
        FreeGates();
        FreeCovers();
        FreeRoadEnds();
        FreePeople();
        _overhead.Clear();
        foreach (var screen in _screens.Values)
        {
            RoomLayer.RemoveChild(screen);
            screen.QueueFree();
        }
        _screens.Clear();
        Stage.Clear();
        ActiveScreen = "";
    }

    /// <summary>Move each screen root so its cells, exits and spots land on their global tiles.</summary>
    private void PlaceScreens()
    {
        foreach (var (id, def) in Plan.Screens)
        {
            var offset = Plan.Offsets[id];
            var screen = _screens[id];
            screen.Position = new Vector3(offset.x - def.Origin.x, 0f, offset.y - def.Origin.y);
            screen.Cells.Visible = false;
            var rect = Plan.Rooms[id];
            _rooms[id] = new Rect2(rect.X, rect.Y, rect.Width, rect.Height);
        }
    }

    /// <summary>The floor's authored torches, in merged layout tiles.</summary>
    private List<AuthoredTorch> MergedTorches()
    {
        var torches = new List<AuthoredTorch>();
        foreach (var (id, def) in Plan.Screens)
            foreach (var torch in def.Torches)
            {
                var merged = Plan.Merged(Plan.Global(id, new PF2eVec(torch.Tile.X, torch.Tile.Y)));
                torches.Add(torch with { Tile = new Vector2I(merged.x, merged.y) });
            }
        return torches;
    }

    /// <summary>Merged-tile rects of the floor's rooms whose screens place their torches by hand.</summary>
    private List<Rect2I> AuthoredRooms()
    {
        var rooms = new List<Rect2I>();
        foreach (var (id, def) in Plan.Screens)
        {
            if (def.Torches.Count == 0) continue;
            var corner = Plan.Merged(Plan.Offsets[id]);
            rooms.Add(new Rect2I(corner.x, corner.y, def.Width, def.Height));
        }
        return rooms;
    }

    private string Biome()
    {
        var biomes = Plan.Screens.Values.Select(def => def.BiomeId).Distinct().ToList();
        if (biomes.Count != 1)
            throw new InvalidOperationException($"Floor {Plan.Floor} screens disagree on biome: {string.Join(", ", biomes)}.");
        return biomes[0];
    }
}
