using System.Collections.Generic;
using Godot;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>The party's walk up to a dead body or a wall symbol while a scene holds it. A cue that turns or poses a hero
/// still on the way puts it at the end of its walk first.</summary>
public partial class FieldSegment
{
    private sealed record Approach(Tween Tween, Vector3 End, Vector2 Facing);

    private readonly Dictionary<Node3D, Approach> _approaches = new();

    /// <summary>Walk the hero <paramref name="id"/> straight to <paramref name="offset"/> from the body,
    /// then turn it to the body. False when there is no body or no floor within a step leads there.</summary>
    public bool ApproachBody(StringName id, Vector2 offset) =>
        Stage.Look?.Dressing?.BodyAt is { } body && ApproachPlace(id, body, offset);

    public bool ApproachSigil(StringName id, Vector2 offset) => Sigil is { } sigil && ApproachPlace(id, sigil.GlobalTransform, offset);

    private bool ApproachPlace(StringName id, Transform3D body, Vector2 offset)
    {
        if (Walker == null) return false;
        var hero = ActorNode(id);
        if (hero is not (PartyWalker or Follower)) return false;
        var from = hero.GlobalPosition;
        var right = (body.Basis.X with { Y = 0f }).Normalized();
        var outward = (body.Basis.Z with { Y = 0f }).Normalized();
        var end = body.Origin + right * offset.X + outward * offset.Y;
        return WalkTo(hero, end, Flat(body.Origin - end));
    }

    /// <summary>Walk a hero straight to <paramref name="end"/>, then turn it to <paramref name="facing"/>. Going
    /// <paramref name="backwards"/> it has that facing all the way.</summary>
    private bool WalkTo(Node3D hero, Vector3 end, Vector2 facing, float? speed = null, bool backwards = false, float eases = 0f, bool offFloor = false)
    {
        FinishApproach(hero);
        var from = hero.GlobalPosition;
        end.Y = from.Y;
        // Someone who stands off the floor walks back onto it.
        offFloor |= Ground?.TryHeightAt(from, out _) == false;
        if (Walker == null || !offFloor && !ClearFloor(from, end)) return false;
        float metres = Flat(end - from).Length();
        float pace = speed ?? Walker.WalkSpeed;
        Turn(hero, backwards ? facing : Flat(end - from));
        ActorOf(hero)?.Sprite.SetPace(true, pace, Walker.ClipSpeed, backwards);
        var eased = new WalkPace(Mathf.Max(metres, 0.01f), pace, eases);
        float rate = -1f;
        var tween = CreateTween();
        _approaches[hero] = new Approach(tween, end, facing);
        tween.TweenMethod(Callable.From<float>(share =>
        {
            // The player took the party back early: the hero goes on from where it is.
            if (!Held) { _approaches.Remove(hero); _arrivals.Remove(hero); tween.Kill(); Place(hero, hero.GlobalPosition); return; }
            float t = share * eased.Seconds;
            var at = from.Lerp(end, eases > 0f ? eased.MetresAt(t) / eased.Metres : share);
            if (eases > 0f && ActorOf(hero)?.Sprite is { } sprite)
            {
                if (rate < 0f) rate = sprite.AnimationSpeed;
                sprite.AnimationSpeed = rate * eased.ShareAt(t);
            }
            hero.GlobalPosition = at with { Y = Ground?.HeightAt(at) ?? at.Y };
        }), 0f, 1f, Mathf.Max(eased.Seconds, 0.01f));
        tween.TweenCallback(Callable.From(() =>
        {
            if (rate >= 0f && ActorOf(hero)?.Sprite is { } sprite) sprite.AnimationSpeed = 1f;
            FinishApproach(hero);
        }));
        return true;
    }

    private void FinishApproach(Node3D? hero)
    {
        if (hero == null || !_approaches.Remove(hero, out var approach)) return;
        approach.Tween.Kill();
        Place(hero, approach.End);
        Turn(hero, approach.Facing);
        Arrived(hero);
    }

    private static void Turn(Node3D hero, Vector2 facing)
    {
        if (hero is PartyWalker walker) walker.Face(facing);
        else if (hero is Follower follower) follower.Face(facing);
    }

    private static CutsceneActor? ActorOf(Node3D? node) => node switch
    {
        PartyWalker walker => walker.Actor,
        Follower follower => follower.Actor,
        FieldFigure figure => figure.Actor,
        _ => null,
    };

    /// <summary>Metres a straight walk may cut into the edge of a piece of furniture.</summary>
    private const float ClipsFurniture = 0.1f;

    /// <summary>True when someone can walk straight there: floor all the way, with no step in it and no furniture across it.</summary>
    private bool ClearFloor(Vector3 from, Vector3 to)
    {
        if (Ground == null) return true;
        int steps = Mathf.Max(1, Mathf.CeilToInt(from.DistanceTo(to) / Walker!.FootRadius));
        float height = from.Y;
        for (int i = 1; i <= steps; i++)
        {
            var at = from.Lerp(to, (float)i / steps);
            if (!Ground.TryHeightAt(at, out float floor) || Mathf.Abs(floor - height) > Walker.MaxStepHeight || Ground.Clearance(at) < -ClipsFurniture) return false;
            height = floor;
        }
        return true;
    }
}
