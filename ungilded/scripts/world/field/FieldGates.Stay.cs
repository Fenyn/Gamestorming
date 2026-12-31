using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.World;

/// <summary>
/// Keeps the party in a room where a body still has something to take. Once every Cross spot of the
/// screen has played, a <see cref="FieldGate"/> stands on its seams until the last item's spot has
/// played. A push on it raises <see cref="FieldSegment.GateRefused"/>.
/// </summary>
public partial class FieldGates
{
    private readonly List<FieldGate> _stays = new();

    /// <summary>The leader pushed against a wall that keeps the party in: screen id and exit id.</summary>
    internal event Action<string, string>? StayBumped;

    /// <summary>The bare walls that keep the party in.</summary>
    public IReadOnlyList<FieldGate> Stays => _stays;

    private bool KeepsParty(string screen)
    {
        var spots = _floor.Spots.Where(s => s.ScreenId == screen).ToList();
        return spots.Where(s => s.Kind == StorySpotKind.Cross).All(_rules.Played)
            && spots.Any(s => !_rules.Played(s) && Stage.Look?.Dressing?.BodyItemsTakenBy(s.BeatId).Count > 0);
    }

    internal void SetStays()
    {
        foreach (var (id, def) in _floor.Plan.Screens)
        {
            bool keeps = KeepsParty(id);
            if (keeps == _stays.Any(g => g.ScreenId == id)) continue;
            if (keeps)
            {
                foreach (var exit in def.Exits)
                    if (_floor.Links.TryGetValue((id, exit.Id), out var link) && link.Kind == SegmentLinkKind.Seam) AddStay(id, def, exit);
                continue;
            }
            foreach (var gate in _stays.Where(g => g.ScreenId == id)) gate.QueueFree();
            _stays.RemoveAll(g => g.ScreenId == id);
        }
    }

    private void AddStay(string id, ScreenDefinition def, ScreenExitData exit)
    {
        if (GateScene == null) return;
        float floor = _floor.TileCentre(id, exit.Tile).Y;
        foreach (var tile in SeamRun(def, exit.Tile))
        {
            var gate = GateScene.Instantiate<FieldGate>();
            gate.ScreenId = id;
            gate.ExitId = exit.Id;
            gate.Leader = _party.Leader;
            gate.Bumped += OnStayBumped;
            gate.LeaderLeft += EndPush;
            RoomLayer.AddChild(gate);
            gate.GlobalPosition = _floor.TileCentre(id, tile) with { Y = floor };
            _stays.Add(gate);
        }
    }

    private void OnStayBumped(FieldGate gate)
    {
        if (!_hold.Blocked && IsNewPush(gate.ScreenId, gate.ExitId)) StayBumped?.Invoke(gate.ScreenId, gate.ExitId);
    }
}
