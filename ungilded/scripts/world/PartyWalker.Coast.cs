using Godot;

namespace Ungilded.World;

/// <summary>The leader's last steps when a story takes the party in the middle of a run: the pace falls to a slow walk and
/// then the body stands, on the ground it would have crossed anyway.</summary>
public partial class PartyWalker
{
    /// <summary>Seconds from the full run to a stand. A slower body stops sooner.</summary>
    [Export] public float CoastSeconds { get; set; } = 0.75f;

    /// <summary>Share of the first pace that the last step still has.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float CoastEndShare { get; set; } = 0.3f;

    private (ulong Frame, float Speed, int Picture) _stride;
    private float _coastFrom, _coastLeft, _coastSpan;

    /// <summary>True while a held body still walks out its run.</summary>
    public bool Coasting => _coastLeft > 0f;

    /// <summary>Walk out the run that <see cref="Frozen"/> ended in this same frame. False when the body stood.</summary>
    public bool Coast()
    {
        if (!_frozen || Coasting || _stride.Frame != Engine.GetProcessFrames() || _stride.Speed < WalkSpeed * 0.5f) return false;
        _coastFrom = _stride.Speed;
        _coastLeft = _coastSpan = CoastSeconds * Mathf.Min(1f, _coastFrom / RunSpeed);
        SetMoving(true, _coastFrom);
        _actor?.Sprite.WalkFrom(_stride.Picture);
        return true;
    }

    private void KeepStride() => _stride = (Engine.GetProcessFrames(), IsMoving ? Speed : 0f, _actor?.Sprite.DrawnFrame ?? 0);

    private void CoastStep(float delta)
    {
        _coastLeft -= delta;
        float speed = _coastFrom * Mathf.Lerp(CoastEndShare, 1f, Mathf.Max(0f, _coastLeft / _coastSpan));
        var before = GlobalPosition;
        Velocity = new Vector3(Facing.X, 0f, Facing.Y).Normalized() * speed;
        MoveAndSlide();
        var after = Ground == null ? GlobalPosition : KeepFooting(before, GlobalPosition);
        if (Ground != null) after.Y = Ground.HeightAt(after);
        GlobalPosition = after;
        bool blocked = new Vector2(after.X - before.X, after.Z - before.Z).Length() < speed * delta * 0.2f;
        if (Coasting && !blocked)
        {
            int picture = _actor?.Sprite.DrawnFrame ?? 0;
            var clip = _actor?.Sprite.DrawnClip;
            SetMoving(true, speed);
            // The run turns into the walk at the same step.
            if (clip != _actor?.Sprite.DrawnClip) _actor?.Sprite.WalkFrom(picture);
            return;
        }
        _coastLeft = 0f;
        Velocity = Vector3.Zero;
        SetMoving(false, 0f);
    }
}
