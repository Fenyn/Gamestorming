using Godot;
using Ungilded.Audio;
using Ungilded.Props;
using Ungilded.Story.Cutscene;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// A sleeper that hangs from a branch (<see cref="Perch"/>). It sleeps in its <see cref="Ungilded.Content.RoamerTemper.Pose"/> clip with its
/// feet on the perch and its shadow on the ground below. As it wakes it plays the <see cref="Ungilded.Content.RoamerTemper.Wake"/> clip: the
/// pictures that name a hand pixel still grip the branch, and over the rest it drops to its home tile and is level in the last one. Then it
/// chases. It hangs itself up again with the same clip backwards.
/// </summary>
public partial class FieldRoamer
{
    /// <summary>Metres it sinks below the straight way down before its wings carry it.</summary>
    [Export] public float DropMetres { get; set; } = 0.15f;

    /// <summary>The middle of the branch, in the world. Null for one that sleeps on the ground.</summary>
    public Vector3? Perch { get; set; }

    /// <summary>The tree the branch belongs to. While the camera looks through all of it, the sleeper is out of sight too.</summary>
    public TreeProp? PerchTree { get; set; }

    /// <summary>True while it hangs, lets go or takes hold.</summary>
    public bool OnPerch => Perch != null && _state is State.Sleep or State.Wake or State.Settle;

    private Vector3 _under;

    private void HangUp()
    {
        if (_actor == null || Perch is not { } perch) return;
        _under = new Vector3(perch.X, GlobalPosition.Y, perch.Z);
        if (Ground != null) _under.Y = Ground.HeightAt(_under);
        GlobalPosition = _under;
        _actor.Face(Vector2.Right);
        _actor.Sprite.HoldPose(Temper.Pose, stays: true);
        KeepHold();
    }

    private void LetGo()
    {
        _state = State.Wake;
        _actor?.Sprite.HoldPose(Temper.Wake, stays: true);
        if (Temper.Cries && _voice.Length > 0) SoundBoard.Instance?.PlayVoice("hurt", _voice);
    }

    private void TakeHold()
    {
        _state = State.Settle;
        Speed = 0f;
        _actor?.Face(Vector2.Right);
        _actor?.Sprite.RewindPose(Temper.Wake);
    }

    public override void _Process(double delta) => KeepHold();

    /// <summary>Put the drawing where its feet, or its fall, have it for the picture and the camera of this frame.</summary>
    private void KeepHold()
    {
        if (_actor == null || Perch is not { } perch || !OnPerch) return;
        var sprite = _actor.Sprite;
        float fallen = _state == State.Sleep ? 0f : Fallen(sprite);
        if (_state != State.Sleep)
        {
            var home = new Vector3(Home.x + 0.5f, _under.Y, Home.y + 0.5f);
            if (Ground != null) home.Y = Ground.HeightAt(home);
            GlobalPosition = _under.Lerp(home, fallen);
            if (_state == State.Wake && fallen > 0f && Leader != null) Face(Leader.GlobalPosition - GlobalPosition);
        }
        // The hold is measured from the node's place under the branch, so the drawing leaves the branch without a step.
        var hold = perch - _under - sprite.PointOf(Grip(sprite));
        _actor.Raise(hold * (1f - fallen) + Vector3.Down * (DropMetres * Mathf.Sin(fallen * Mathf.Pi)));
        _actor.Visible = _state != State.Sleep || PerchTree is not { Shown: < 0.5f };
        if (_state == State.Sleep || !sprite.ClipOver) return;
        if (_state == State.Settle) FallAsleep();
        else
        {
            _actor.Raise(Vector3.Zero);
            Pose("");
            _state = State.Chase;
        }
    }

    /// <summary>The pixel of the feet, also after they let go.</summary>
    private static Vector2I Grip(Ungilded.Combat.BillboardSpriteAnimator sprite) => sprite.HandPixel ?? sprite.HandPixelIn(sprite.DrawnClip ?? "", 0) ?? Vector2I.Zero;

    /// <summary>How far it is from the branch (0) to level flight (1), from the pictures after it lets go.</summary>
    private static float Fallen(Ungilded.Combat.BillboardSpriteAnimator sprite)
    {
        var clip = sprite.DrawnClip ?? "";
        int grips = 0;
        while (sprite.HandPixelIn(clip, grips) != null) grips++;
        float from = Ungilded.Combat.BillboardSpriteAnimator.ClipSeconds(sprite.Pictures, clip, grips), all = sprite.ClipSeconds(clip);
        float share = Mathf.Clamp((sprite.ClipAt - from) / Mathf.Max(0.01f, all - from), 0f, 1f);
        return share * share * (3f - 2f * share);
    }
}
