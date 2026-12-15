using System;
using System.Collections.Generic;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// Gated exits of a <see cref="FieldSegment"/>: an exit whose picture line names a gate spot stays
/// shut until that spot has played this run. A shut interact exit (a climb, a jump) refuses its use
/// and raises <see cref="GateRefused"/>; a shut seam gets a <see cref="FieldGate"/> wall on every floor
/// tile of its edge run, which raises the same when the leader bumps it. Playing the spot, or
/// <see cref="MarkPlayed"/>, opens the gate at once. The host answers a refusal with a line.
/// </summary>
public partial class FieldSegment
{
    [Export] public PackedScene? GateScene { get; set; }

    /// <summary>Screen id and exit id of a shut exit the leader tried.</summary>
    public event Action<string, string>? GateRefused;

    /// <summary>The walls standing on shut seams of the built floor.</summary>
    public IReadOnlyList<FieldGate> Gates => _gates;

    private readonly List<FieldGate> _gates = new();

    /// <summary>True while the exit's gate spot has not played. An exit with no gate is never gated.</summary>
    public bool IsGated(string screen, string exitId)
    {
        foreach (var exit in Plan.Screens[screen].Exits)
            if (exit.Id == exitId) return exit.GateSpot is { } gate && !State.PlayedSpots.Contains(gate);
        return false;
    }

    /// <summary>Count a spot as played and open whatever it gated.</summary>
    public void MarkPlayed(string screen, string spot)
    {
        State.PlayedSpots.Add((screen, spot));
        OpenGates();
    }

    private void WireGates()
    {
        if (GateScene == null) return;
        foreach (var (id, def) in Plan.Screens)
            foreach (var exit in def.Exits)
            {
                if (exit.GateSpot == null || !IsGated(id, exit.Id)) continue;
                if (!_links.TryGetValue((id, exit.Id), out var link) || link.Kind != SegmentLinkKind.Seam) continue;
                foreach (var tile in SeamRun(def, exit.Tile))
                {
                    var gate = GateScene.Instantiate<FieldGate>();
                    gate.ScreenId = id;
                    gate.ExitId = exit.Id;
                    gate.Leader = _leader;
                    gate.Bumped += OnGateBumped;
                    RoomLayer.AddChild(gate);
                    gate.GlobalPosition = TileCentre(id, tile);
                    _gates.Add(gate);
                }
            }
    }

    /// <summary>The floor tiles of the screen edge the seam exit stands on, contiguous with it: the
    /// whole width a party could walk across.</summary>
    private static IEnumerable<PF2eVec> SeamRun(ScreenDefinition def, PF2eVec exit)
    {
        var layout = def.Layout;
        bool alongX = exit.y == 0 || exit.y == layout.Height - 1;
        var step = alongX ? new PF2eVec(1, 0) : new PF2eVec(0, 1);
        yield return exit;
        foreach (int sign in new[] { -1, 1 })
            for (var tile = new PF2eVec(exit.x + step.x * sign, exit.y + step.y * sign);
                layout.IsInBounds(tile.x, tile.y) && IsOpenFloor(layout, tile);
                tile = new PF2eVec(tile.x + step.x * sign, tile.y + step.y * sign))
                yield return tile;
    }

    private static bool IsOpenFloor(MapLayout layout, PF2eVec tile) =>
        layout.GetTile(tile.x, tile.y) is TileRole.Ground or TileRole.Bridge or TileRole.DifficultTerrain;

    /// <summary>Free the walls of every seam whose gate spot has played.</summary>
    private void OpenGates()
    {
        for (int i = _gates.Count - 1; i >= 0; i--)
        {
            var gate = _gates[i];
            if (IsGated(gate.ScreenId, gate.ExitId)) continue;
            _gates.RemoveAt(i);
            gate.GetParent()?.RemoveChild(gate);
            gate.QueueFree();
        }
    }

    private void FreeGates()
    {
        foreach (var gate in _gates)
        {
            gate.GetParent()?.RemoveChild(gate);
            gate.QueueFree();
        }
        _gates.Clear();
    }

    private void OnGateBumped(FieldGate gate)
    {
        if (Blocked) return;
        GD.Print($"[FieldSegment] exit {gate.ScreenId}:{gate.ExitId} is shut");
        GateRefused?.Invoke(gate.ScreenId, gate.ExitId);
    }
}
