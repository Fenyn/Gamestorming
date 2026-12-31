using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story.Cutscene;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Walks the merchant's cart and the party east together to their places, while the field holds the party.</summary>
public partial class Caravan : Node
{
    [Export] public FieldSegment Field { get; set; } = null!;
    [Export] public PackedScene CartScene { get; set; } = null!;
    [Export] public float Speed { get; set; } = 0.91f;

    /// <summary>Pictures of the walk between one hero and the next, so that they do not march in step.</summary>
    [Export] public int PicturesApart { get; set; } = 3;

    private readonly record struct Place(Node3D Body, CutsceneActor? Actor, Vector3 Goal);

    /// <summary>The longest step of one frame, so that a slow frame after a map is built moves nobody ahead.</summary>
    private const double LongestFrame = 0.1;

    private RollingCart? _cart;
    private Vector3 _goal;
    private Place[] _party = Array.Empty<Place>();
    private TaskCompletionSource? _arrived;

    /// <summary>Metres still to go.</summary>
    public float Left { get; private set; }

    /// <summary>Done once everyone is at their place, or gone.</summary>
    public Task Arrived => _arrived?.Task ?? Task.CompletedTask;

    public override void _Ready() => SetProcess(false);

    /// <summary>Put a cart on the road to <paramref name="spot"/> with the party round it, and set out.</summary>
    /// <param name="places">Where each of the party stands in the end, the leader first.</param>
    /// <param name="metres">How far all of them have to go.</param>
    public void SetOut(Node3D spot, Node3D[] places, float metres)
    {
        Leave();
        if (Field.Party.Walker is not { } leader) return;
        _cart = CartScene.Instantiate<RollingCart>();
        spot.AddChild(_cart);
        _goal = spot.GlobalPosition;
        IEnumerable<(Node3D Body, CutsceneActor? Actor)> party = Field.Party.Followers.Select(follower => ((Node3D)follower, follower.Actor)).Prepend((leader, leader.Actor));
        _party = party.Zip(places, (hero, place) => new Place(hero.Body, hero.Actor, place.GlobalPosition)).ToArray();
        _cart.Puller.HeightAt = at => Field.Stage.GroundAt(at);
        _arrived = new();
        MoveTo(metres);
        for (int i = 0; i < _party.Length; i++) _party[i].Actor?.Sprite.WalkFrom(i * PicturesApart);
        Field.People.Welcome(_cart);
        SetProcess(true);
    }

    /// <summary>Be <paramref name="metres"/> before the end at once.</summary>
    public void SkipTo(float metres)
    {
        if (IsProcessing() && metres < Left) MoveTo(metres);
    }

    /// <summary>She puts the cart down.</summary>
    public Task SetDown() => _cart?.SetDown() ?? Task.CompletedTask;

    /// <summary>Take the cart and her away.</summary>
    public void Leave()
    {
        SetProcess(false);
        Field.People.Dismiss();
        if (IsInstanceValid(_cart)) _cart!.QueueFree();
        _cart = null;
        _party = Array.Empty<Place>();
        _arrived?.TrySetResult();
    }

    public override void _Process(double delta)
    {
        MoveTo(Mathf.Max(0f, Left - Speed * (float)Math.Min(delta, LongestFrame)));
        if (Left > 0f) return;
        SetProcess(false);
        _cart!.Stop();
        foreach (var hero in _party) hero.Actor?.Sprite.SetPace(false, 0f, 0f);
        _arrived?.TrySetResult();
    }

    private void MoveTo(float left)
    {
        Left = left;
        _cart!.Roll(OnRoad(_goal), Speed);
        foreach (var (body, actor, goal) in _party)
        {
            body.GlobalPosition = OnRoad(goal);
            actor?.Face(Vector2.Right);
            actor?.Sprite.SetPace(true, Speed, Speed);
        }
    }

    private Vector3 OnRoad(Vector3 goal)
    {
        var at = goal + Vector3.Left * Left;
        return at with { Y = Field.Stage.GroundAt(at) };
    }
}
