using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>Rooms made while the game runs (a dungeon), in place of painted screens. Each one stands on a floor of its
/// own, so one is built at a time, and its doorways lead to the others.</summary>
public interface IMadeRooms
{
    /// <summary>Read again each time a room is built.</summary>
    IReadOnlyList<ScreenDefinition> Definitions { get; }

    /// <summary>The party goes into a room. The call comes before the room is built.</summary>
    void Entering(string room, string exit);

    /// <summary>The scene of one room, with its exits and spots. It is not in the tree yet.</summary>
    ScreenScene Scene(string room);

    /// <summary>False for a square nobody walks on, in room squares: deep water, a boulder.</summary>
    bool CanStand(string room, PF2eVec square);

    FieldEncounter FightOf(string room, ScreenRoamerData mark);

    EnemySpriteDefinition? SpriteOf(FieldEncounter fight);

    /// <summary>What to say over a doorway that is shut, or null for one the party can use.</summary>
    string? ShutText(string room, string exit);

    /// <summary>A spot the party can use again and again, as a camp.</summary>
    bool Repeats(string room, string spot);

    /// <summary>False for a spot the party can't use now: a find nobody has noticed, or one that is used up.</summary>
    bool IsOpen(string room, string spot);

    /// <summary>A room as it looks now. In its definition the secret doors stand open.</summary>
    MapLayout Shown(string room);

    /// <summary>The exits of a room that are secret doors nobody has opened.</summary>
    IReadOnlyList<string> SecretExits(string room);

    /// <summary>The exit of the secret door that a spot opens, or null.</summary>
    string? SecretBehind(string room, string spot);

    /// <summary><see cref="Shown"/> with one of those doors open.</summary>
    MapLayout ShownWith(string room, string exit);

    /// <summary>The finds of a room that show as used up.</summary>
    IReadOnlyCollection<string> UsedFinds(string room);
}

/// <summary>What a <see cref="FieldSegment"/> does differently over <see cref="IMadeRooms"/>: it draws a room as a fight
/// draws its board, and the party can be more than two.</summary>
public partial class FieldSegment
{
    /// <summary>Set before the segment enters the tree. Null reads <see cref="Screens"/>.</summary>
    public IMadeRooms? MadeRooms { get; set; }

    /// <summary>The heroes from the leader back, set before the segment enters the tree. Empty takes the two of
    /// <see cref="WalkerScene"/> and <see cref="FollowerScene"/>.</summary>
    public IReadOnlyList<StringName> HeroIds { get; set; } = Array.Empty<StringName>();

    /// <summary>Everyone who walks behind the leader, in order.</summary>
    public IReadOnlyList<Follower> Followers => _followers;

    private readonly List<Follower> _followers = new();

    /// <summary>Doorways send the party on after this.</summary>
    public event Action<string>? RoomEntered;

    /// <summary>Metres kept between two heroes who stand beside each other.</summary>
    private const float Elbow = 0.8f;

    /// <summary>Squares round the leader that are searched for a place to stand.</summary>
    private const int CrowdReach = 3;

    /// <summary>Put the party into <paramref name="room"/> at one of its exits, as a stair does.</summary>
    public void GoTo(string room, string exit) => RunMove(() => EnterRoom(room, exit));

    private async System.Threading.Tasks.Task EnterRoom(string room, string exit)
    {
        MadeRooms?.Entering(room, exit);
        StartScreen = room;
        PlanWorld();
        await _transition.ClimbAsync(room, exit);
        if (IsInstanceValid(this)) RoomEntered?.Invoke(room);
    }

    /// <summary>Show a short label over the leader.</summary>
    public void Say(string text)
    {
        if (Walker != null) ShowLabel(text, Walker.GlobalPosition);
    }

    /// <summary>Show a find of the room the party stands in as used up.</summary>
    public void UseRoomThing(string find)
    {
        Stage.UseFind(find);
        HideCue();
    }

    /// <summary>Build the room the party stands in again, after something in it changed.</summary>
    public void Refresh()
    {
        if (Suspended || Walker == null) return;
        var (at, facing) = (Walker.GlobalPosition, Walker.Facing);
        string room = ActiveScreen;
        TearDownFloor();
        PlanWorld();
        BuildFloor(World.FloorOf[room]);
        PlaceParty(at, facing);
        SetActiveRoom(room, false);
    }

    private FieldGround GroundOf(MapLayout layout)
    {
        var origin = new Vector2I(Plan.Origin.x, Plan.Origin.y);
        if (MadeRooms is not { } made) return new FieldGround(Stage.HeightMap, layout, origin);
        string room = Plan.Screens.Keys.First();
        return new FieldGround(Stage.HeightMap, layout, origin, tile => !made.CanStand(room, tile));
    }

    private IEnumerable<Func<bool>?> SpawnFollowers(Vector3 at)
    {
        for (int i = 2; i < HeroIds.Count && FollowerScene != null; i++)
        {
            yield return HeroReady(HeroIds[i]);
            var follower = FollowerScene.Instantiate<Follower>();
            follower.HeroId = HeroIds[i];
            follower.Target = _followers.Count > 0 ? _followers[^1] : Walker;
            follower.Ground = Ground;
            Party.AddChild(follower);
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
                if (!Plan.IsFloor(next) || !Ground.TryHeightAt(middle, out float height) || !Ground.TryHeightAt(edge, out float over)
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
        var def = Plan.Screens[screen];
        var tile = def.Exits.First(e => e.Id == exit).Tile;
        // A stair stands in the middle of a room and lets out toward the camera, or where there is room.
        var step = SegmentLayout.EdgeStep(def, tile) ?? new[] { new PF2eVec(0, -1), new PF2eVec(-1, 0), new PF2eVec(1, 0), new PF2eVec(0, 1) }
            .FirstOrDefault(way => MadeRooms?.CanStand(screen, new PF2eVec(tile.x - way.x, tile.y - way.y)) == true, new PF2eVec(0, -1));
        var inward = new PF2eVec(-step.x, -step.y);
        var global = Plan.Global(screen, tile);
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
