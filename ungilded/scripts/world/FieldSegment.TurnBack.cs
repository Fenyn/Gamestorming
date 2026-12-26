using System.Linq;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.World;

/// <summary>What a <see cref="TurnBack"/> does round its lines: the camera's look at its <see cref="TurnBack.View"/>, and the party's
/// walk back.</summary>
public partial class FieldSegment
{
    /// <summary>Metres to which the picture is sharp in a view, whose subject may be far off.</summary>
    private const float ViewSharpTo = 200f;

    private Camera3D? _view;
    private Tween? _viewTween;
    private float _viewShare, _viewLift;

    /// <summary>What <paramref name="person"/> has to say now, or null.</summary>
    private TalkEntry? TalkOf(WardPerson person) => person is TurnBack back ? _moment == null ? back.Entry(Companion != null) : null : TalkEntry.Now(person.Talks, State);

    /// <summary>End the talk of a <see cref="TurnBack"/>: the camera comes back while the party walks. Nothing for any other talk.</summary>
    public async Task TurnBackAsync()
    {
        if (_talk?.Person is not TurnBack back || Walker == null) return;
        WalkBack(back);
        double seconds = _view != null ? back.ViewSeconds : 0d;
        if (_view != null) MoveView(back, 0f);
        for (double waited = 0; waited < seconds || _approaches.Count > 0; waited += GetProcessDeltaTime())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
        }
        CloseView();
    }

    private void WalkBack(TurnBack back)
    {
        var leader = Walker!;
        var way = back.BackWay == Vector2.Zero ? -leader.Facing : back.BackWay.Normalized();
        float metres = back.MetresBack(leader.GlobalPosition, way);
        var step = new Vector3(way.X, 0f, way.Y) * metres;
        if (!WalkTo(leader, leader.GlobalPosition + step, way))
        {
            GD.PushWarning($"[FieldSegment] {back.Name}: no floor {metres:0.0} m back along {way}.");
            return;
        }
        if (Companion is { Posted: false } friend) WalkTo(friend, friend.GlobalPosition + step, way);
    }

    private void OpenView(TurnBack back)
    {
        if (back.View == null || _view != null) return;
        var play = Camera.Camera;
        _view = new Camera3D { Fov = play.Fov, Near = play.Near, Far = play.Far, CullMask = play.CullMask, Environment = play.Environment };
        if (GetViewport().FindWorld3D()?.CameraAttributes?.Duplicate() is CameraAttributes attributes) _view.Attributes = attributes;
        AddChild(_view);
        (_view.GlobalTransform, _view.HOffset, _view.VOffset) = (play.GlobalTransform, play.HOffset, play.VOffset);
        _viewLift = LiftOverBox(back);
        _view.MakeCurrent();
        _viewShare = 0f;
        TakeView(back);
        MoveView(back, 1f);
    }

    /// <summary>Ease between the play camera, wherever that is by then, and the marker.</summary>
    private void MoveView(TurnBack back, float to)
    {
        var play = Camera.Camera;
        var mark = back.View!.GlobalTransform.Orthonormalized();
        var blur = (GetViewport().FindWorld3D()?.CameraAttributes as CameraAttributesPractical, _view!.Attributes as CameraAttributesPractical);
        _viewTween?.Kill();
        _viewTween = CreateTween();
        _viewTween.TweenMethod(Callable.From<float>(share =>
        {
            if (_view == null) return;
            _viewShare = share;
            _view.GlobalTransform = Between(play.GlobalTransform, mark, share);
            (_view.HOffset, _view.VOffset) = (Mathf.Lerp(play.HOffset, 0f, share), Mathf.Lerp(play.VOffset, _viewLift, share));
            ChangeForView(back, share);
            _view.Fov = Mathf.Lerp(play.Fov, back.ViewFov, share);
            if (blur is not ({ } from, { } mine)) return;
            mine.DofBlurNearDistance = Mathf.Lerp(from.DofBlurNearDistance, 0f, share);
            mine.DofBlurFarDistance = Mathf.Lerp(from.DofBlurFarDistance, ViewSharpTo, share);
        }), _viewShare, to, back.ViewSeconds).SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
    }

    /// <summary>The lens offset that lifts the leader over the text box, by as much of the picture as in a held room. What is far off
    /// hardly moves.</summary>
    private float LiftOverBox(TurnBack back)
    {
        var mark = back.View!.GlobalTransform.Orthonormalized();
        float metres = (mark.Origin - Walker!.GlobalPosition).Dot(mark.Basis.Z);
        return Camera.RoomDialogueShift.Y * 2f * Mathf.Max(metres, 0f) * Mathf.Tan(Mathf.DegToRad(back.ViewFov) / 2f);
    }

    /// <summary>A camera part of the way from one to the other. It turns the short way round and stays level.</summary>
    private static Transform3D Between(Transform3D from, Transform3D to, float share)
    {
        var (a, b) = (from.Basis.Orthonormalized().GetEuler(), to.Basis.GetEuler());
        var turn = new Vector3(Mathf.LerpAngle(a.X, b.X, share), Mathf.LerpAngle(a.Y, b.Y, share), Mathf.LerpAngle(a.Z, b.Z, share));
        return new Transform3D(Basis.FromEuler(turn), from.Origin.Lerp(to.Origin, share));
    }

    /// <summary>Give the picture back to the play camera at once.</summary>
    private void CloseView()
    {
        if (_view == null) return;
        _viewTween?.Kill();
        LeaveView();
        Camera.Camera.MakeCurrent();
        _view.QueueFree();
        _view = null;
        // The cut follows the camera in steps of some degrees, so the way back can end between two.
        foreach (var screen in _screens.Values)
            foreach (var cutaway in screen.FindChildren("*", nameof(Node3D), owned: false).OfType<HouseCutaway>()) cutaway.Refresh();
    }
}
