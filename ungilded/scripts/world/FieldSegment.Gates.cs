using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// Gated exits of a <see cref="FieldSegment"/>. An exit whose picture line says <c>gate</c> stays
/// shut until its spot (a lever) has played this run. One whose line says <c>key</c> stays shut until
/// the party reaches it after its spot (where the key is) has played, or reaches it from the far side.
/// A shut seam gets a <see cref="FieldGate"/> wall on every tile of its edge run and one <see cref="BarredGate"/>
/// across them, whose leaves stay open once unlocked; a shut climb down stands under water (FieldSegment.Water.cs). A shut exit refuses its use, shows a
/// state label and raises <see cref="GateRefused"/>, which the host may answer with a line. A gate the
/// key opens raises <see cref="GateUnlocked"/>, and with <see cref="OpensAfterLines"/> it opens once the
/// host gives the party back.
/// </summary>
public partial class FieldSegment
{
    [Export] public PackedScene? GateScene { get; set; }

    /// <summary>The <see cref="BarredGate"/> that stands on a gated seam, shut or open.</summary>
    [Export] public PackedScene? BarsScene { get; set; }

    /// <summary>Metres the wall of a shut seam stands on toward the gate from the middle of its tiles, so
    /// the party stops near the bars and still on the tile before.</summary>
    [Export] public float GateWallShift { get; set; } = 0.2f;

    /// <summary>Seconds after the leaves start to swing that the party can walk through.</summary>
    [Export] public float GateClearSeconds { get; set; } = 0.7f;

    /// <summary>State labels over a keyed gate, a flooded hatch and a pulled lever.</summary>
    [Export] public string LockedText { get; set; } = "Locked";
    [Export] public string FloodedText { get; set; } = "Flooded";
    [Export] public string LeverText { get; set; } = "Sluice open";

    [Export] public float LeverPullSeconds { get; set; } = 0.4f;

    /// <summary>Screen id and exit id of a shut exit the leader tried.</summary>
    public event Action<string, string>? GateRefused;

    /// <summary>Screen id and exit id of a gate the party's key has just turned in.</summary>
    public event Action<string, string>? GateUnlocked;

    /// <summary>The host answers <see cref="GateUnlocked"/> with lines and then frees the party.</summary>
    public bool OpensAfterLines { get; set; }

    private bool _opensAfter;

    /// <summary>The walls standing on shut seams of the built floor.</summary>
    public IReadOnlyList<FieldGate> Gates => _gates;

    private readonly List<FieldGate> _gates = new();

    /// <summary>The barred gates of the built floor, shut and open.</summary>
    public IReadOnlyList<BarredGate> BarredGates => _bars;

    private readonly List<BarredGate> _bars = new();

    /// <summary>True while the exit is shut. An exit with no gate is never gated.</summary>
    public bool IsGated(string screen, string exitId)
    {
        var exit = ExitData(screen, exitId);
        if (exit.GateSpot is not { } gate) return false;
        return !State.UnlockedExits.Contains((screen, exitId)) && (exit.Keyed || !State.PlayedSpots.Contains(gate));
    }

    /// <summary>Count a spot as played and open whatever it gated.</summary>
    public void MarkPlayed(string screen, string spot)
    {
        State.PlayedSpots.Add((screen, spot));
        OpenGates();
        SetStays();
        SetGlints();
    }

    private ScreenExitData ExitData(string screen, string exitId) =>
        Plan.Screens[screen].Exits.FirstOrDefault(e => e.Id == exitId);

    /// <summary>Open a keyed gate the leader stands at, when the party has its key or stands on its
    /// far side. False when it stays shut, and for a gate a lever opens.</summary>
    private bool Unlock(string screen, string exitId)
    {
        var exit = ExitData(screen, exitId);
        if (!exit.Keyed || exit.GateSpot is not { } key) return false;
        bool far = OnFarSide(exit);
        if (!State.PlayedSpots.Contains(key) && !far) return false;
        if (!State.UnlockedExits.Add((screen, exitId))) return true;
        GD.Print($"[FieldSegment] exit {screen}:{exitId} is unlocked");
        _opensAfter = OpensAfterLines && !far;
        if (!_opensAfter) OpenGates();
        if (!far) GateUnlocked?.Invoke(screen, exitId);
        return true;
    }

    private void OpenAfterLines()
    {
        if (!_opensAfter) return;
        _opensAfter = false;
        OpenGates();
    }

    private bool OnFarSide(ScreenExitData exit) =>
        _leader != null && Plan.RoomAt(Ungilded.Terrain.GridSpace.WorldToGrid(_leader.GlobalPosition)) == exit.TargetScreen;

    private void RefuseGate(string screen, string exitId, Vector3 at)
    {
        GD.Print($"[FieldSegment] exit {screen}:{exitId} is shut");
        ShowLabel(ExitData(screen, exitId).Keyed ? LockedText : FloodedText, at);
        if (ExitData(screen, exitId).Keyed) Audio.SoundBoard.Instance?.Play("gate_locked");
        NoteDrowned(screen, exitId, at);
        GateRefused?.Invoke(screen, exitId);
    }

    /// <summary>True for an examined spot that opens an exit somewhere in the field by itself: a lever.</summary>
    private bool WorksGate(StorySpot spot) => spot.Kind == StorySpotKind.Examine
        && _definitions.Any(def => def.Exits.Any(e => !e.Keyed && e.GateSpot == (spot.ScreenId, spot.Id)));

    private void PullLever(StorySpot spot, float seconds)
    {
        var tile = Plan.Merged(Ungilded.Terrain.GridSpace.WorldToGrid(spot.GlobalPosition));
        Stage.Look?.Dressing?.PullLever(new Vector2I(tile.x, tile.y), seconds);
    }

    /// <summary>Stand the levers already pulled this run in their pulled pose on a new floor build.</summary>
    private void SetPulledLevers()
    {
        foreach (var spot in _spots)
            if (WorksGate(spot) && State.PlayedSpots.Contains((spot.ScreenId, spot.Id))) PullLever(spot, 0f);
    }

    private void WireGates()
    {
        foreach (var (id, def) in Plan.Screens)
            foreach (var exit in def.Exits)
            {
                if (exit.GateSpot == null || !_links.TryGetValue((id, exit.Id), out var link)) continue;
                if (link.Kind == SegmentLinkKind.Seam)
                {
                    AddBars(id, def, exit);
                    if (IsGated(id, exit.Id)) AddGateWalls(id, def, exit);
                }
                if (link.Kind != SegmentLinkKind.Climb) continue;
                AddTide(id, def, exit);
                if (State.DrainedExits.Contains((id, exit.Id))) AddSpills(id, def, exit);
                else AddFlood(id, def, exit);
            }
    }

    private void AddBars(string id, ScreenDefinition def, ScreenExitData exit)
    {
        if (BarsScene == null) return;
        var way = SeamWay(def, exit.Tile);
        var bars = BarsScene.Instantiate<BarredGate>();
        bars.ScreenId = id;
        bars.ExitId = exit.Id;
        RoomLayer.AddChild(bars);
        bars.GlobalPosition = TileCentre(id, exit.Tile) + way * 0.5f;
        bars.RotateY(Mathf.Atan2(way.X, way.Z));
        _bars.Add(bars);
        if (!IsGated(id, exit.Id)) OpenBars(bars, atOnce: true);
    }

    /// <summary>Open the gate for good. From then on its upper part goes with the wall it is fixed to, so
    /// it never stands between the camera and a party beyond it. A shut gate always shows.</summary>
    private void OpenBars(BarredGate bars, bool atOnce)
    {
        bars.Open(atOnce);
        int margin = Stage.Skirt?.Margin ?? 0;
        var wall = Plan.Merged(Ungilded.Terrain.GridSpace.WorldToGrid(bars.WallPoint));
        Stage.Cutaway?.Track(bars.Upper, wall.x + margin, wall.y + margin);
    }

    /// <summary>The way out over the screen edge the seam exit stands on.</summary>
    private static Vector3 SeamWay(ScreenDefinition def, PF2eVec exit) => SeamAlongX(def, exit)
        ? exit.y == 0 ? Vector3.Forward : Vector3.Back
        : exit.x == 0 ? Vector3.Left : Vector3.Right;

    private void AddGateWalls(string id, ScreenDefinition def, ScreenExitData exit)
    {
        if (GateScene == null) return;
        var shift = SeamWay(def, exit.Tile) * GateWallShift;
        float floor = TileCentre(id, exit.Tile).Y;
        foreach (var tile in SeamRun(def, exit.Tile))
        {
            var gate = GateScene.Instantiate<FieldGate>();
            gate.ScreenId = id;
            gate.ExitId = exit.Id;
            gate.Leader = _leader;
            gate.Bumped += OnGateBumped;
            RoomLayer.AddChild(gate);
            gate.GlobalPosition = (TileCentre(id, tile) with { Y = floor }) + shift;
            _gates.Add(gate);
        }
    }

    private static bool SeamAlongX(ScreenDefinition def, PF2eVec exit) =>
        exit.y == 0 || exit.y == def.Layout.Height - 1;

    /// <summary>The open tiles of the screen edge the seam exit stands on, contiguous with it: the
    /// width a party could walk across, and any channel beside it, so the bars reach both walls.</summary>
    private static IEnumerable<PF2eVec> SeamRun(ScreenDefinition def, PF2eVec exit)
    {
        var layout = def.Layout;
        var step = SeamAlongX(def, exit) ? new PF2eVec(1, 0) : new PF2eVec(0, 1);
        yield return exit;
        foreach (int sign in new[] { -1, 1 })
            for (var tile = new PF2eVec(exit.x + step.x * sign, exit.y + step.y * sign);
                layout.IsInBounds(tile.x, tile.y) && IsOpen(layout, tile);
                tile = new PF2eVec(tile.x + step.x * sign, tile.y + step.y * sign))
                yield return tile;
    }

    private static bool IsOpen(MapLayout layout, PF2eVec tile) =>
        layout.GetTile(tile.x, tile.y) is TileRole.Ground or TileRole.Bridge or TileRole.DifficultTerrain or TileRole.Water;

    /// <summary>Open every gate of the built floor that is no longer shut.</summary>
    private void OpenGates()
    {
        for (int i = _gates.Count - 1; i >= 0; i--)
        {
            var gate = _gates[i];
            if (IsGated(gate.ScreenId, gate.ExitId)) continue;
            _gates.RemoveAt(i);
            gate.Open(GateClearSeconds);
        }
        foreach (var bars in _bars)
            if (!bars.IsOpen && !IsGated(bars.ScreenId, bars.ExitId)) OpenBars(bars, atOnce: false);
    }

    /// <summary>Free the gates with the floor, and any wall still waiting on a swinging leaf.</summary>
    private void FreeGates()
    {
        foreach (var node in RoomLayer.GetChildren().Where(n => n is FieldGate or BarredGate))
        {
            RoomLayer.RemoveChild(node);
            node.QueueFree();
        }
        _gates.Clear();
        _bars.Clear();
        _stays.Clear();
        FreeWater();
    }

    private void OnGateBumped(FieldGate gate)
    {
        if (Blocked || Unlock(gate.ScreenId, gate.ExitId)) return;
        RefuseGate(gate.ScreenId, gate.ExitId, ExitCentre(gate.ScreenId, gate.ExitId));
    }
}
