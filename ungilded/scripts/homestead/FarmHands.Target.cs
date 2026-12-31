using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Gathering;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>What the next swing works on: the spot or the square that <see cref="FarmAim"/> points at. The mark on the ground shows it.</summary>
public partial class FarmHands
{
    /// <summary>Metres of a square's edge a spot can lie over and still not count as on it.</summary>
    [Export] public float SpotEdge { get; set; } = 0.25f;

    /// <summary>Metres from the middle of a spot at which the pointer is on it, as the screen shows it.</summary>
    [Export] public float SpotWidth { get; set; } = 0.35f;

    private FarmAim _aim = null!;

    /// <summary>The corner the squares are counted from, seen from above.</summary>
    private Vector2 Corner => Ground == null ? Vector2.Zero : Flat(Ground.GlobalPosition);

    /// <summary>The middle of the square aimed at, seen from above.</summary>
    private Vector2 AimedMiddle => Corner + _aim.Square + Vector2.One / 2f;

    /// <summary>Pick the spot, the water or the square. No more than one of them is set.</summary>
    private void Target(PartyWalker leader)
    {
        _aim.Look(leader, Corner);
        var held = State.Pack.Held;
        var near = Spots.Where(spot => spot.IsOpen).ToList();
        var (x, y) = (_aim.Square.X, _aim.Square.Y);
        bool works = Ground != null && State.ActionAt(x, y) != FarmAction.None;
        _thing = Aimed(near.Where(spot => spot.Data.Works(held)).ToList(), leader);
        // With the pointer on nothing of use, what the bare hand can take in front still counts.
        if (_thing == null && !works && _aim.Points) _thing = Nearest(near.Where(spot => spot.Data.WorkedWith.Count == 0), Flat(leader.GlobalPosition) + leader.Facing * Reach);
        _water = _thing == null ? _angler.Aim(Field, held) : null;
        if (_thing == null && _water == null && !works) _thing = Aimed(near, leader);
        _square = _thing == null && _water == null && Ground != null && (works || State.Farm.At(x, y) != null) ? (x, y) : null;
    }

    /// <summary>The spot under the pointer, or else the one on the square aimed at. Where there are no squares to work, any spot close to the aim will do.</summary>
    private GatherSpot? Aimed(IReadOnlyList<GatherSpot> spots, PartyWalker leader)
    {
        if (_aim.Points && UnderPointer(spots) is { } pointed) return pointed;
        var square = new Rect2(Corner + _aim.Square, Vector2.One).Grow(-SpotEdge);
        var on = spots.Where(spot => spot.Foot.DistanceTo(AimedMiddle) < SquareSearch && spot.Touches(square)).MinBy(spot => spot.Foot.DistanceTo(AimedMiddle));
        return on ?? (Ground == null ? Nearest(spots, Flat(leader.GlobalPosition) + _aim.Way * Reach) : null);
    }

    private const float SquareSearch = 2f;

    private GatherSpot? Nearest(IEnumerable<GatherSpot> spots, Vector2 ahead)
        => spots.Where(spot => spot.Foot.DistanceTo(ahead) <= SpotReach).MinBy(spot => spot.Foot.DistanceTo(ahead));

    /// <summary>The spot beside the leader that the pointer is on, from its foot up to its words.</summary>
    private GatherSpot? UnderPointer(IEnumerable<GatherSpot> spots)
    {
        if (GetViewport().GetCamera3D() is not { } camera) return null;
        var mouse = _aim.Mouse;
        float best = 1f;
        GatherSpot? found = null;
        foreach (var spot in spots)
        {
            var by = (Vector2I)(spot.Foot - Corner).Floor() - _aim.Foot;
            if (Mathf.Abs(by.X) > 1 || Mathf.Abs(by.Y) > 1) continue;
            var foot = camera.UnprojectPosition(spot.GlobalPosition);
            float metre = camera.UnprojectPosition(spot.GlobalPosition + camera.GlobalBasis.X).DistanceTo(foot);
            var top = camera.UnprojectPosition(spot.GlobalPosition + Vector3.Up * spot.WordHeight);
            float far = Geometry2D.GetClosestPointToSegment(mouse, foot, top).DistanceTo(mouse) / (metre * SpotWidth);
            if (far < best) (found, best) = (spot, far);
        }
        return found;
    }

    /// <summary>Turn the leader to what the swing works on.</summary>
    private void FaceTarget(PartyWalker leader)
    {
        var by = _aim.Square - _aim.Foot;
        var to = Ground == null && _thing != null ? _thing.Foot - Flat(leader.GlobalPosition) : by != Vector2I.Zero ? by : _aim.Way;
        leader.Face(to);
    }
}
