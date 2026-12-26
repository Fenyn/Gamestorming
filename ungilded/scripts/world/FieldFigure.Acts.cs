using System.Linq;
using Godot;
using Ungilded.Fx;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>What a figure does in a <see cref="MapScene"/>, where it leaves the node it was placed on.</summary>
public partial class FieldFigure
{
    /// <summary>The way a body breaks up on screen (x right, y down).</summary>
    [Export] public Vector2 CrumbleSweep { get; set; } = Vector2.Down;

    private Vector3? _at;

    /// <summary>Where they stand, or where their walk ends.</summary>
    public Vector3 Standing => _at ?? GlobalPosition;

    /// <summary>Be at <paramref name="point"/> at once.</summary>
    public void StandAt(Vector3 point, Vector2 facing)
    {
        if (Actor is not { } actor || Gone) return;
        _tween?.Kill();
        _at = OnFloor(point);
        actor.Place(Vector2I.Zero, ToLocal(_at.Value), facing);
        actor.Sprite.SetUnseen(0f);
        Present = true;
        // Once this picture's clip and turn are set too.
        actor.Lantern.CallDeferred(Ungilded.Combat.HandLantern.MethodName.Follow);
    }

    /// <summary>Go straight to <paramref name="point"/>, then turn to <paramref name="facing"/>. An empty
    /// <paramref name="clip"/> walks with the art's own. With <paramref name="keepFacing"/> they look that way from the start.</summary>
    public void Go(Vector3 point, float speed, Vector2 facing, StringName clip, bool keepFacing = false)
    {
        if (Actor is not { } actor || !Present) return;
        _at = OnFloor(point);
        if (keepFacing) actor.Face(facing);
        actor.Walk(StepsBetween(actor.GlobalPosition, _at.Value).Skip(1).ToList(), facing, 1f / Mathf.Max(0.1f, speed), keepFacing, clip);
    }

    /// <summary>As <see cref="Go"/>, slowly at both ends. It stops on picture <paramref name="endsOn"/> of the walk, and
    /// <paramref name="stays"/> there. <paramref name="clipSpeed"/> is the pace <paramref name="clip"/> was drawn for.</summary>
    public void GoEased(Vector3 point, WalkPace pace, Vector2 facing, StringName clip, float clipSpeed, int endsOn, bool stays, bool keepFacing, int startsOn = -1)
    {
        if (Actor is not { } actor || !Present) return;
        var from = actor.GlobalPosition;
        _at = OnFloor(point);
        var heading = new Vector2(point.X - from.X, point.Z - from.Z);
        actor.WalkEased(share => ToLocal(OnFloor(from.Lerp(point, share))), pace, keepFacing ? facing : heading, facing, clip, clipSpeed, endsOn, stays, startsOn);
    }

    /// <summary>Break into dust, as a creature does that dies in a fight.</summary>
    public void Crumble()
    {
        if (Actor is not { } actor || Gone) return;
        var dust = FxLibrary.DeathDustScene.Instantiate<DeathDust>();
        dust.Erosion = actor.Sprite.BeginErosion(CrumbleSweep, GD.Randi());
        if (dust.Erosion == null)
        {
            dust.Free();
            Leave(ShowSeconds);
            return;
        }
        Gone = true;
        Present = false;
        Restart();
        _tween!.TweenMethod(Callable.From<float>(share => actor.Sprite.ErosionProgress = share), 0f, 1f, dust.SweepSeconds);
        _tween.TweenCallback(Callable.From(actor.Hide));
        dust.Position = actor.Position;
        AddChild(dust);
    }

    private Vector3 OnFloor(Vector3 point) => HeightAt == null ? point : point with { Y = HeightAt(point) };
}
