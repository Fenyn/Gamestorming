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
/// A shut seam gets a <see cref="FieldGate"/>, iron bars with a wall in them, on every tile of its
/// edge run; a shut climb down stands under water (FieldSegment.Water.cs). A shut exit refuses its use, shows a
/// state label and raises <see cref="GateRefused"/>, which the host may answer with a line. A gate the
/// key opens raises <see cref="GateUnlocked"/>, and with <see cref="OpensAfterLines"/> it sinks once the
/// host gives the party back.
/// </summary>
public partial class FieldSegment
{
    [Export] public PackedScene? GateScene { get; set; }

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
                if (link.Kind == SegmentLinkKind.Seam && IsGated(id, exit.Id)) AddBars(id, def, exit);
                if (link.Kind != SegmentLinkKind.Climb) continue;
                AddTide(id, def, exit);
                if (State.DrainedExits.Contains((id, exit.Id))) AddSpills(id, def, exit);
                else AddFlood(id, def, exit);
            }
    }

    private void AddBars(string id, ScreenDefinition def, ScreenExitData exit)
    {
        if (GateScene == null) return;
        bool alongX = SeamAlongX(def, exit.Tile);
        float floor = TileCentre(id, exit.Tile).Y;
        foreach (var tile in SeamRun(def, exit.Tile))
        {
            var gate = GateScene.Instantiate<FieldGate>();
            gate.ScreenId = id;
            gate.ExitId = exit.Id;
            gate.Leader = _leader;
            gate.HasLock = exit.Keyed && tile == exit.Tile;
            gate.Bumped += OnGateBumped;
            RoomLayer.AddChild(gate);
            gate.GlobalPosition = TileCentre(id, tile) with { Y = floor };
            if (!alongX) gate.RotateY(Mathf.Pi / 2f);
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
            gate.Open();
        }
    }

    /// <summary>Free the gates with the floor, and any gate still sinking.</summary>
    private void FreeGates()
    {
        foreach (var node in RoomLayer.GetChildren().Where(n => n is FieldGate))
        {
            RoomLayer.RemoveChild(node);
            node.QueueFree();
        }
        _gates.Clear();
        _stays.Clear();
        FreeWater();
    }

    private void OnGateBumped(FieldGate gate)
    {
        if (Blocked || Unlock(gate.ScreenId, gate.ExitId)) return;
        RefuseGate(gate.ScreenId, gate.ExitId, ExitCentre(gate.ScreenId, gate.ExitId));
    }
}
