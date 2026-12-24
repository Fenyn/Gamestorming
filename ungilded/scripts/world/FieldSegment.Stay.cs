using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.World;

/// <summary>
/// Keeps the party in a room where a body still has something to take. Once every Cross spot of the
/// screen has played, a bare <see cref="FieldGate"/> stands on its seams until the last item's spot has
/// played. A push on it raises <see cref="GateRefused"/>. What can be taken right now glints.
/// </summary>
public partial class FieldSegment
{
    private readonly List<FieldGate> _stays = new();

    /// <summary>The bare walls that keep the party in.</summary>
    public IReadOnlyList<FieldGate> Stays => _stays;

    private bool Played(StorySpot spot) => State.PlayedSpots.Contains((spot.ScreenId, spot.Id));

    private bool KeepsParty(string screen)
    {
        var spots = _spots.Where(s => s.ScreenId == screen).ToList();
        return spots.Where(s => s.Kind == StorySpotKind.Cross).All(Played)
            && spots.Any(s => !Played(s) && Stage.Look?.Dressing?.BodyItemsTakenBy(s.BeatId).Count > 0);
    }

    private void SetStays()
    {
        foreach (var (id, def) in Plan.Screens)
        {
            bool keeps = KeepsParty(id);
            if (keeps == _stays.Any(g => g.ScreenId == id)) continue;
            if (keeps)
            {
                foreach (var exit in def.Exits)
                    if (_links.TryGetValue((id, exit.Id), out var link) && link.Kind == SegmentLinkKind.Seam) AddStay(id, def, exit);
                continue;
            }
            foreach (var gate in _stays.Where(g => g.ScreenId == id)) gate.QueueFree();
            _stays.RemoveAll(g => g.ScreenId == id);
        }
    }

    private void AddStay(string id, ScreenDefinition def, ScreenExitData exit)
    {
        if (GateScene == null) return;
        float floor = TileCentre(id, exit.Tile).Y;
        foreach (var tile in SeamRun(def, exit.Tile))
        {
            var gate = GateScene.Instantiate<FieldGate>();
            gate.Bare = true;
            gate.ScreenId = id;
            gate.ExitId = exit.Id;
            gate.Leader = _leader;
            gate.Bumped += OnStayBumped;
            RoomLayer.AddChild(gate);
            gate.GlobalPosition = TileCentre(id, tile) with { Y = floor };
            _stays.Add(gate);
        }
    }

    private void OnStayBumped(FieldGate gate)
    {
        if (!Blocked) GateRefused?.Invoke(gate.ScreenId, gate.ExitId);
    }

    /// <summary>Glint what an examined spot can take now. Nothing glints while the party is held.</summary>
    private void SetGlints()
    {
        if (_spots.Count == 0) return;
        Stage.Look?.Dressing?.SetGlints(_held
            ? Array.Empty<string>()
            : _spots.Where(s => s.IsExamined && CanPlay(s)).Select(s => s.BeatId).ToHashSet());
    }
}
