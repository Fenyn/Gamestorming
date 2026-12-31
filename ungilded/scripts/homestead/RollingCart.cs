using System;
using System.Threading.Tasks;
using Godot;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>The merchant's handcart on the move, with her between the shafts. The wheels turn by the metres it rolls.</summary>
public partial class RollingCart : Node3D
{
    /// <summary>All that tips over the axle, and the wheels that stay on it.</summary>
    [Export] public Node3D Body { get; set; } = null!;
    [Export] public Node3D[] Wheels { get; set; } = Array.Empty<Node3D>();
    [Export] public float WheelRadius { get; set; } = 0.55f;

    /// <summary>How far the body tips back while she holds the shafts up.</summary>
    [Export] public float HeldDegrees { get; set; } = 7f;
    [Export] public float SetDownSeconds { get; set; } = 0.5f;

    [Export] public WardPerson Puller { get; set; } = null!;
    [Export] public StringName PullClip { get; set; } = "";

    /// <summary>Metres per second at which the feet of <see cref="PullClip"/> stay in place, and its picture for a stop with the shafts in hand.</summary>
    [Export] public float PullClipSpeed { get; set; } = 1f;
    [Export] public int StopPicture { get; set; }

    /// <summary>Where she stands once she is out of the shafts, the way she looks there, and how fast she goes.</summary>
    [Export] public Node3D Outside { get; set; } = null!;
    [Export] public Vector2 OutsideFacing { get; set; } = Vector2.Right;
    [Export] public float StepSpeed { get; set; } = 1.1f;

    public override void _Ready() => Tip(HeldDegrees);

    /// <summary>Be at <paramref name="to"/>, pulled there along world X.</summary>
    public void Roll(Vector3 to, float speed)
    {
        float turn = (to.X - GlobalPosition.X) / WheelRadius;
        GlobalPosition = to;
        foreach (var wheel in Wheels) wheel.RotateZ(-turn);
        if (Puller.Actor is not { } actor) return;
        actor.Sprite.WalkClip = PullClip;
        actor.Face(Vector2.Right);
        actor.Sprite.SetPace(true, speed, PullClipSpeed);
    }

    /// <summary>Stand with the shafts still in her hands.</summary>
    public void Stop()
    {
        if (Puller.Actor is not { } actor) return;
        actor.Sprite.SetPace(false, 0f, 0f);
        actor.Sprite.HoldPose(PullClip, stays: true, StopPicture, still: true);
    }

    /// <summary>Put the shafts down and step out from between them.</summary>
    public async Task SetDown()
    {
        if (Puller.Actor is { } actor) (actor.Sprite.WalkClip, actor.Sprite.HeldPose) = ("", "");
        var from = Puller.GlobalPosition;
        var way = Outside.GlobalPosition - from;
        var facing = new Vector2(way.X, way.Z);
        var tween = CreateTween();
        tween.TweenMethod(Callable.From<float>(Tip), HeldDegrees, 0f, SetDownSeconds).SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.In);
        tween.TweenMethod(Callable.From<float>(share => Puller.LeadOn(from + way * share, facing, StepSpeed)), 0f, 1f, facing.Length() / StepSpeed);
        await ToSignal(tween, Tween.SignalName.Finished);
        Puller.LeadStand(Outside.GlobalPosition, OutsideFacing);
    }

    private void Tip(float degrees) => Body.RotationDegrees = new Vector3(0f, 0f, degrees);
}
