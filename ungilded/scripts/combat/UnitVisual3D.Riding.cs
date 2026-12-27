using Godot;

namespace Ungilded.Combat;

public partial class UnitVisual3D
{
    /// <summary>How far up a rider's body its seat is, as a share of the body height. The legs below it are behind the mount.</summary>
    [Export(PropertyHint.Range, "0,1,0.01")] public float SeatShareOfBody { get; set; } = 0.4f;

    /// <summary>How far behind its body a rider's or a ridden mount's shadow caster stands, in metres. The two bodies are
    /// centimetres apart, so at the usual distance one's caster lies in the other's picture and stripes it.</summary>
    [Export] public float PairShadowPush { get; set; } = 0.25f;

    /// <summary>True while the unit is shown on another's back, with no ring or shadow of its own.</summary>
    public bool Riding => Carrier != null;

    /// <summary>The unit this one is shown on.</summary>
    public UnitVisual3D? Carrier { get; private set; }

    /// <summary>True while another unit sits on this one. Its HP plate then hangs under the rider's.</summary>
    public bool Ridden { get; private set; }

    public void SetRidden(bool ridden)
    {
        if (Ridden == ridden) return;
        Ridden = ridden;
        PushShadow();
        if (!ridden) _hpBar.RestPosition = new Vector3(0f, _hpBarY + BoardPlateLift, 0f);
        // A ridden creature has no timeline entry, so its plate carries the letter alone.
        if (_hpBar.NumberText.Length == 0 || !char.IsDigit(_hpBar.NumberText[0])) SetTimelineNumber(0);
    }

    /// <summary>World place of <paramref name="rider"/>'s token when its seat is on this unit's saddle, drawn
    /// <paramref name="behind"/> metres behind it, or in front where the mount's own art would hide the rider. Both bodies are flat pictures in the camera's plane.</summary>
    public Vector3 SeatFor(UnitVisual3D rider, float behind)
    {
        if (GetViewport().GetCamera3D() is not { } camera || _sprite.SaddlePoint is not { } saddle) return GlobalPosition;
        var basis = camera.GlobalBasis.Orthonormalized();
        float middle = rider._sprite.Position.Y, seat = rider.GlowBodyHeight * rider.SeatShareOfBody;
        if (_sprite.RiderInFront) behind = -behind;
        return saddle - basis.Z * behind - Vector3.Up * (middle + rider.LiftMetres) - basis.Y * (seat - middle);
    }

    private void PushShadow()
    {
        _sprite.SetShadowPush(Riding || Ridden ? PairShadowPush : null);
        // The seat is placed in the plane of the pictures, so the pair keeps their depth.
        _sprite.StandLean = Riding || Ridden ? 0f : SpriteStand.Board;
    }

    public void SetCarrier(UnitVisual3D? mount)
    {
        if (Carrier == mount) return;
        Carrier = mount;
        PushShadow();
        bool riding = _ringHidden = mount != null;
        _ring.Visible = !riding;
        if (_shadow != null) _shadow.Visible = !riding;
    }
}
