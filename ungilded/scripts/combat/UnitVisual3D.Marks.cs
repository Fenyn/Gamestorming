using Godot;
using Ungilded.Fx;

namespace Ungilded.Combat;

public partial class UnitVisual3D
{
    private Tween? _markTween;
    private int _markWeight = -1;

    public void EndMark()
    {
        _markTween?.Kill();
        _markWeight = -1;
        if (IsInstanceValid(_sprite)) _sprite.ClearMark();
    }

    /// <summary>A big effect leaves soot, frost, sparks or dust on the body for a while. It wears off by itself.</summary>
    /// <param name="from">The way back to the source on the board, x and z.</param>
    public void TakeMark(ThreeMarkLook look, Vector2 from, float delay)
    {
        // A cantrip does not wipe off what a big moment left.
        if (_dead || look.Weight < _markWeight) return;
        _markWeight = look.Weight;
        var side = Vector2.Zero;
        if (GetViewport()?.GetCamera3D() is { } camera)
        {
            var toward = camera.GlobalBasis.Inverse() * new Vector3(from.X, 0, from.Y);
            side = new Vector2(toward.X, toward.Y);
        }
        _markTween?.Kill();
        _sprite.DressMark(look, side);
        _sprite.SetMark(0, 0, 0);
        var (rise, stay, clear) = (look.BodySeconds.X, look.BodySeconds.Y, look.BodySeconds.Z);
        float whole = rise + stay + clear;
        void At(float time)
        {
            float cover = time < rise ? time / rise : time < rise + stay ? 1 : 1 - (time - rise - stay) / clear;
            _sprite.SetMark(cover * look.BodyCover, Mathf.Clamp(1 - time / look.BodyHeatSeconds, 0, 1), time < look.FlashShapeSeconds ? 1 : 0);
        }
        _markTween = CreateTween();
        if (delay > 0) _markTween.TweenInterval(delay);
        _markTween.TweenMethod(Callable.From<float>(At), 0f, whole, whole);
        _markTween.TweenCallback(Callable.From(EndMark));
    }
}
