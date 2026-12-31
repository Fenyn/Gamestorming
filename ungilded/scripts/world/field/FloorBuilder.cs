using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Look;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>Reads the screens of a <see cref="FieldSegment"/>, plans its floors, and builds and frees one floor at a time. The order
/// in which the components take part in a build and a teardown is here and nowhere else.</summary>
internal sealed class FloorBuilder
{
    internal required FieldInputs Inputs { get; init; }
    internal required PartyHold Hold { get; init; }
    internal required BuiltFloor Floor { get; init; }

    /// <summary>Every screen's definition. The builder fills the list, and the gate rules and the roamers read it.</summary>
    internal required List<ScreenDefinition> Definitions { get; init; }
    internal required Godot.Collections.Array<Vector2I> Offsets { get; init; }
    internal required Godot.Collections.Dictionary<string, int> ClimbWalls { get; init; }

    internal required FieldParty Party { get; init; }
    internal required FieldDressing Dressing { get; init; }
    internal required FieldRoamers Roamers { get; init; }
    internal required FieldPeople People { get; init; }
    internal required FieldWater Water { get; init; }
    internal required FieldGates Gates { get; init; }
    internal required FieldCutaway Cutaway { get; init; }
    internal required FieldOverhead Overhead { get; init; }
    internal required FieldRooms Rooms { get; init; }
    internal required FieldInteractions Interactions { get; init; }
    internal required FieldCue Cue { get; init; }
    internal required FieldActors Actors { get; init; }
    internal required FieldScenes Scenes { get; init; }
    internal required FieldTalk Talk { get; init; }

    private readonly Dictionary<string, PackedScene> _sceneOf = new();

    private TerrainStage Stage => Inputs.Stage;
    private Node3D RoomLayer => Inputs.RoomLayer;
    private IMadeRooms? MadeRooms => Inputs.MadeRooms;

    /// <summary>Every floor of the field, once <see cref="PlanWorld"/> has run.</summary>
    internal WorldPlan World { get; private set; } = null!;

    internal void PlanWorld(string startScreen)
    {
        var authored = new Dictionary<string, PF2eVec>();
        if (MadeRooms != null)
        {
            Definitions.Clear();
            Definitions.AddRange(MadeRooms.Definitions);
            foreach (var room in Definitions) authored[room.Layout.Name] = new PF2eVec(0, 0);
        }
        for (int i = 0; i < Definitions.Count && i < Offsets.Count; i++)
            authored[Definitions[i].Layout.Name] = new PF2eVec(Offsets[i].X, Offsets[i].Y);
        World = WorldPlan.Build(Definitions, authored, startScreen);
    }

    /// <summary>Instance a screen once to read its definition; only the built floor's screens
    /// stay in the tree.</summary>
    internal void ReadScreen(PackedScene scene)
    {
        var screen = Host(scene);
        var def = GridMapLayoutReader.Read(screen);
        if (!Dressing.PlainEdges.Contains(def.Layout.Name)) RoadEnds.Widen(def);
        Definitions.Add(def);
        _sceneOf[def.Layout.Name] = scene;
        RoomLayer.RemoveChild(screen);
        screen.QueueFree();
    }

    /// <summary>Take another painting of a map whose floor does not stand now. The party finds it when it comes back.</summary>
    internal void ReplaceScreen(PackedScene scene, string startScreen)
    {
        ReadScreen(scene);
        var made = Definitions[^1];
        Definitions.RemoveAt(Definitions.Count - 1);
        Definitions[Definitions.FindIndex(def => def.Layout.Name == made.Layout.Name)] = made;
        PlanWorld(startScreen);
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

    internal IEnumerable<Func<bool>?> FloorSteps(int floor)
    {
        Floor.Begin(World.Floors[floor]);
        var plan = Floor.Plan;
        Roamers.RequestSprites();
        foreach (var id in plan.Screens.Keys) Floor.Add(id, MadeRooms != null ? Host(MadeRooms.Scene(id)) : Host(_sceneOf[id]));
        PlaceScreens();

        var layout = plan.Layout;
        var render = SetStage(layout);
        Stage.LookId = People.FloorLook();
        Rooms.OpenDay();
        yield return null;
        foreach (var step in Stage.BuildSteps(render, Floor.Biome(), layout.Width, layout.Height, MadeRooms != null || OpenAir.Is(Floor.Biome()) ? null : new HaloPlan { GroundFromEdge = true }))
            yield return step;
        People.ForgetFigures();
        Scenes.Forget();
        Dressing.PlaceLandmarks();
        Rooms.KeepDustIn();
        Dressing.PlaceRoadEnds();
        Dressing.ShowNeighbourLandmarks(World);
        foreach (var step in Cutaway.FindRoomCuts()) yield return step;
        Floor.Ground = GroundOf(layout);
        Floor.Ground.AddFurniture(RoomLayer);
        Party.TakeGround();

        yield return null;
        Interactions.WireExits();
        Gates.WireGates();
        yield return null;
        Interactions.WireSpots();
        Interactions.WireChests();
        Rooms.WireTorches();
        Gates.SetPulledLevers();
        Interactions.ShowLooted();
        Gates.SetStays();
        Interactions.SetGlints();
        Water.WireSluices();
        Cutaway.WireCovers();
        People.WirePeople();
        Actors.WireThings();
        People.ShowSwaps();
        Actors.ShowThings();
        People.RunMoment(atOnce: true);
        People.TintAgain();
        Overhead.WireOverhead();
        yield return null;
        foreach (var step in Roamers.WirePacks()) yield return step;
        foreach (var step in Roamers.WireRoamers()) yield return step;
        Rooms.ApplyDim();
        Dressing.LookAgain();
        Party.ShareLeader();
        Roamers.FreezeRoamers(Hold.Blocked);
        Cutaway.BuildSecretsAhead();
    }

    /// <summary>Free the built floor: its screen nodes, the stage's terrain and everything wired to
    /// them. The stage's reused nodes (look, backdrop, cutaway) stay and are re-set by the next build.</summary>
    internal void TearDownFloor()
    {
        Rooms.StopFade();
        Cue.ForgetCue();
        Cutaway.DropSecrets();
        Interactions.DropDeferred();
        Floor.ForgetAreas();
        Rooms.ForgetTorches();
        Roamers.FreeRoamers();
        Gates.FreeGates();
        Cutaway.FreeCovers();
        Dressing.FreeRoadEnds();
        People.FreePeople();
        Actors.FreeThings();
        Talk.Forget();
        Overhead.ForgetPieces();
        foreach (var screen in Floor.Screens.Values)
        {
            RoomLayer.RemoveChild(screen);
            screen.QueueFree();
        }
        Floor.ForgetScreens();
        Stage.Clear();
        Floor.ActiveScreen = "";
    }

    /// <summary>Tell the stage what this floor has besides its layout. Returns the layout it draws.</summary>
    private MapLayout SetStage(MapLayout layout)
    {
        var plan = Floor.Plan;
        Stage.Position = new Vector3(plan.Origin.x, 0f, plan.Origin.y);
        // A made room is drawn from its own layout, as a fight there draws it.
        bool made = MadeRooms != null;
        Stage.Walked = made ? layout : null;
        var render = made ? MadeRooms!.Shown(plan.Screens.Keys.First()) : plan.Screens.Keys.Any(Dressing.OpenDrops.Contains) ? layout : SegmentVoidFill.Fill(layout);
        Stage.FieldDressing = !made;
        Stage.UsedFinds = made ? MadeRooms!.UsedFinds(plan.Screens.Keys.First()) : Array.Empty<string>();
        Stage.TorchMode = made ? default : TorchMode.AuthoredOnly;
        Stage.FieldTorches = made ? null : MergedTorches();
        Stage.FieldAuthoredRooms = made ? null : AuthoredRooms();
        Stage.FieldProps = plan.Screens
            .SelectMany(pair => FieldSites.Props(pair.Value, layout, tile => plan.Merged(plan.Global(pair.Key, tile)), Inputs.State.Tutorial))
            .ToList();
        Stage.FieldClimbs = plan.Links.Where(l => l.Kind == SegmentLinkKind.Climb)
            .Select(l => FieldSites.Climb(layout, plan.Merged(plan.ExitTile(l.FromScreen, l.FromExit)), plan.Floor,
                World.FloorOf[l.ToScreen], plan.Screens[l.FromScreen].Exits.First(e => e.Id == l.FromExit).Stairs,
                plan.Screens[l.FromScreen].StartYaw, ClimbWalls.TryGetValue($"{l.FromScreen}:{l.FromExit}", out int side) ? side : null))
            .Concat(plan.Screens.SelectMany(pair => FieldSites.StreetClimbs(pair.Value, layout, tile => plan.Merged(plan.Global(pair.Key, tile)))))
            .ToList();
        Stage.FieldBasins = plan.Screens.SelectMany(pair => pair.Value.Exits.Where(e => e.GateSpot != null)
                .SelectMany(e => WaterLevels.Basin(pair.Value.Layout, e.Tile)).Select(t => plan.Merged(plan.Global(pair.Key, t))))
            .Select(t => new Vector2I(t.x, t.y)).ToHashSet();
        Stage.FieldBareTiles = Dressing.BareTiles();
        Stage.Neighbours = Dressing.Neighbours(World);
        return render;
    }

    /// <summary>Move each screen root so its cells, exits and spots land on their global tiles.</summary>
    private void PlaceScreens()
    {
        foreach (var (id, def) in Floor.Plan.Screens)
        {
            var offset = Floor.Plan.Offsets[id];
            var screen = Floor.Screens[id];
            screen.Position = new Vector3(offset.x - def.Origin.x, 0f, offset.y - def.Origin.y);
            screen.Cells.Visible = false;
            var rect = Floor.Plan.Rooms[id];
            Floor.SetRoomRect(id, new Rect2(rect.X, rect.Y, rect.Width, rect.Height));
        }
    }

    /// <summary>The floor's authored torches, in merged layout tiles.</summary>
    private List<AuthoredTorch> MergedTorches()
    {
        var torches = new List<AuthoredTorch>();
        foreach (var (id, def) in Floor.Plan.Screens)
            foreach (var torch in def.Torches)
            {
                var merged = Floor.Plan.Merged(Floor.Plan.Global(id, new PF2eVec(torch.Tile.X, torch.Tile.Y)));
                torches.Add(torch with { Tile = new Vector2I(merged.x, merged.y) });
            }
        return torches;
    }

    /// <summary>Merged-tile rects of the floor's rooms whose screens place their torches by hand.</summary>
    private List<Rect2I> AuthoredRooms()
    {
        var rooms = new List<Rect2I>();
        foreach (var (id, def) in Floor.Plan.Screens)
        {
            if (def.Torches.Count == 0) continue;
            var corner = Floor.Plan.Merged(Floor.Plan.Offsets[id]);
            rooms.Add(new Rect2I(corner.x, corner.y, def.Width, def.Height));
        }
        return rooms;
    }

    private FieldGround GroundOf(MapLayout layout)
    {
        var origin = new Vector2I(Floor.Plan.Origin.x, Floor.Plan.Origin.y);
        if (MadeRooms is not { } made) return new FieldGround(Stage.HeightMap, layout, origin);
        string room = Floor.Plan.Screens.Keys.First();
        return new FieldGround(Stage.HeightMap, layout, origin, tile => !made.CanStand(room, tile));
    }
}
