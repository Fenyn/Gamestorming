using System.Collections.Generic;
using Godot;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>The party's walk up to a dead body while a scene holds it. A cue that turns or poses a hero
/// still on the way puts it at the end of its walk first.</summary>
public partial class FieldSegment
{
    private sealed record Approach(Tween Tween, Vector3 End, Vector2 Facing);

    private readonly Dictionary<Node3D, Approach> _approaches = new();

    /// <summary>Walk the hero <paramref name="id"/> straight to <paramref name="offset"/> from the body,
    /// then turn it to the body. False when there is no body or no floor within a step leads there.</summary>
    public bool ApproachBody(StringName id, Vector2 offset)
    {
        if (Walker == null || Stage.Look?.Dressing?.BodyAt is not { } body) return false;
        var hero = ActorNode(id);
        if (hero is not (PartyWalker or Follower)) return false;
        FinishApproach(hero);
        var from = hero.GlobalPosition;
        var right = (body.Basis.X with { Y = 0f }).Normalized();
        var outward = (body.Basis.Z with { Y = 0f }).Normalized();
        var end = body.Origin + right * offset.X + outward * offset.Y;
        end.Y = from.Y;
        if (!ClearFloor(from, end)) return false;
        float metres = Flat(end - from).Length();
        Turn(hero, Flat(end - from));
        ActorOf(hero)?.Sprite.SetPace(true, Walker.WalkSpeed, Walker.ClipSpeed);
        var tween = CreateTween();
        _approaches[hero] = new Approach(tween, end, Flat(body.Origin - end));
        tween.TweenMethod(Callable.From<float>(share =>
        {
            // The player took the party back early: the hero goes on from where it is.
            if (!Held) { _approaches.Remove(hero); tween.Kill(); Place(hero, hero.GlobalPosition); return; }
            var at = from.Lerp(end, share);
            hero.GlobalPosition = at with { Y = Ground?.HeightAt(at) ?? at.Y };
        }), 0f, 1f, Mathf.Max(metres / Walker.WalkSpeed, 0.01f));
        tween.TweenCallback(Callable.From(() => FinishApproach(hero)));
        return true;
    }

    private void FinishApproach(Node3D? hero)
    {
        if (hero == null || !_approaches.Remove(hero, out var approach)) return;
        approach.Tween.Kill();
        Place(hero, approach.End);
        Turn(hero, approach.Facing);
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
        _ => null,
    };

    private bool ClearFloor(Vector3 from, Vector3 to)
    {
        if (Ground == null) return true;
        int steps = Mathf.Max(1, Mathf.CeilToInt(from.DistanceTo(to) / Walker!.FootRadius));
        float height = from.Y;
        for (int i = 1; i <= steps; i++)
        {
            if (!Ground.TryHeightAt(from.Lerp(to, (float)i / steps), out float floor) || Mathf.Abs(floor - height) > Walker.MaxStepHeight) return false;
            height = floor;
        }
        return true;
    }
}
