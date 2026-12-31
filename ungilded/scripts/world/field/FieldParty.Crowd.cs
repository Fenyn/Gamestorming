using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Terrain;
using static Ungilded.World.FloorPlane;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

public partial class FieldParty
{
    /// <summary>The heroes from the leader back, set before the segment enters the tree. Empty takes the two of
    /// <see cref="WalkerScene"/> and <see cref="FollowerScene"/>.</summary>
    public IReadOnlyList<StringName> HeroIds { get; set; } = Array.Empty<StringName>();

    /// <summary>Everyone who walks behind the leader, in order.</summary>
    public IReadOnlyList<Follower> Followers => _followers;

    private readonly List<Follower> _followers = new();

    /// <summary>Metres kept between two heroes who stand beside each other.</summary>
    private const float Elbow = 0.8f;

    /// <summary>Squares round the leader that are searched for a place to stand.</summary>
    private const int CrowdReach = 3;

    /// <summary>Free everyone behind the leader, who goes on alone.</summary>
    internal void GoAlone()
    {
        foreach (var follower in _followers) follower.QueueFree();
        _followers.Clear();
        Companion = null;
        FollowerScene = null;
        HeroIds = HeroIds.Take(1).ToArray();
    }

    private IEnumerable<Func<bool>?> SpawnFollowers(Vector3 at)
    {
        for (int i = 2; i < HeroIds.Count && FollowerScene != null; i++)
        {
            yield return HeroReady(HeroIds[i]);
            var follower = FollowerScene.Instantiate<Follower>();
            follower.HeroId = HeroIds[i];
            follower.Target = _followers.Count > 0 ? _followers[^1] : Walker;
            follower.Ground = _floor.Ground;
            AddChild(follower);
            follower.Teleport(at);
            _followers.Add(follower);
        }
    }

    /// <summary>Stand everyone behind the first follower in the squares near the leader, each in one of their own.</summary>
    private void PlaceCrowd(Vector2 facing)
    {
        if (_followers.Count < 2 || Leader == null) return;
        var taken = new List<Vector3> { Leader.GlobalPosition, _followers[0].GlobalPosition };
        var open = CrowdSquares(Leader.GlobalPosition).ToList();
        foreach (var follower in _followers.Skip(1))
        {
            var last = taken[^1];
            var spot = open.Where(at => taken.All(other => Flat(at - other).Length() >= Elbow))
                .OrderBy(at => Flat(at - last).Length()).Select(at => (Vector3?)at).FirstOrDefault() ?? last;
            follower.Teleport(spot);
            follower.Face(facing);
            taken.Add(spot);
        }
    }

    /// <summary>The middles of the squares a hero can walk to from <paramref name="from"/> in a few steps.</summary>
    private IEnumerable<Vector3> CrowdSquares(Vector3 from)
    {
        float step = Walker?.MaxStepHeight ?? 0f;
        var first = GridSpace.WorldToGrid(from);
        var heights = new Dictionary<PF2eVec, float> { [first] = from.Y };
        var queue = new Queue<PF2eVec>();
        queue.Enqueue(first);
        while (queue.Count > 0)
        {
            var at = queue.Dequeue();
            foreach (var side in FloorPlan.Sides)
            {
                var next = new PF2eVec(at.x + side.x, at.y + side.y);
                if (heights.ContainsKey(next) || Mathf.Abs(next.x - first.x) + Mathf.Abs(next.y - first.y) > CrowdReach) continue;
                var middle = new Vector3(next.x + 0.5f, 0f, next.y + 0.5f);
                // The edge between two squares is where a cliff shows.
                var edge = new Vector3((at.x + next.x + 1) * 0.5f, 0f, (at.y + next.y + 1) * 0.5f);
                if (!_floor.Plan.IsFloor(next) || !_floor.Ground.TryHeightAt(middle, out float height) || !_floor.Ground.TryHeightAt(edge, out float over)
                    || Mathf.Abs(over - (height + heights[at]) * 0.5f) > step) continue;
                heights[next] = height;
                queue.Enqueue(next);
                yield return middle with { Y = height };
            }
        }
    }

    /// <summary>Two squares in from a doorway where there is room, so the party does not stand in it.</summary>
    private (PF2eVec Tile, PF2eVec Inward) DoorArrival(string screen, string exit)
    {
        var def = _floor.Plan.Screens[screen];
        var tile = def.Exits.First(e => e.Id == exit).Tile;
        // A stair stands in the middle of a room and lets out toward the camera, or where there is room.
        var step = SegmentLayout.EdgeStep(def, tile) ?? new[] { new PF2eVec(0, -1), new PF2eVec(-1, 0), new PF2eVec(1, 0), new PF2eVec(0, 1) }
            .FirstOrDefault(way => MadeRooms?.CanStand(screen, new PF2eVec(tile.x - way.x, tile.y - way.y)) == true, new PF2eVec(0, -1));
        var inward = new PF2eVec(-step.x, -step.y);
        var global = _floor.Plan.Global(screen, tile);
        var best = global;
        for (int i = 1; i <= 2; i++)
        {
            var next = new PF2eVec(global.x + inward.x * i, global.y + inward.y * i);
            var square = new PF2eVec(tile.x + inward.x * i, tile.y + inward.y * i);
            if (MadeRooms?.CanStand(screen, square) != true) break;
            best = next;
        }
        return (best, inward);
    }
}
