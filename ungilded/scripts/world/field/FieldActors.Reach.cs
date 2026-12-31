using Godot;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

/// <summary>A hero's step up to someone they are about to touch (<see cref="Story.Cutscene.ReachCue"/>).</summary>
public partial class FieldActors
{
    /// <summary>Metres the one who reaches stands nearer to the camera, so their hand is drawn in front.</summary>
    private const float ReachInFront = 0.06f;

    public bool StepWithinReach(StringName id, StringName other, Vector2I hand, Vector2I at)
    {
        if (ActorNode(id) is not (PartyWalker or Follower) || ActorNode(id) is not { } hero || ActorOf(hero)?.Sprite is not { } reaches
            || ActorNode(other) is not { } body || ActorOf(body)?.Sprite is not { } touched) return false;
        FinishApproach(hero);
        var right = (Camera.Camera.GlobalBasis.X with { Y = 0f }).Normalized();
        var nearer = (Camera.Camera.GlobalBasis.Z with { Y = 0f }).Normalized();
        float side = (hero.GlobalPosition - body.GlobalPosition).Dot(right) >= 0f ? 1f : -1f;
        float arm = Mathf.Abs(reaches.PointOf(hand).Dot(right));
        var end = body.GlobalPosition + right * (touched.PointOf(at).Dot(right) + side * arm) + nearer * ReachInFront;
        return WalkTo(hero, end, Flat(body.GlobalPosition - end));
    }
}
