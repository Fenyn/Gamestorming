using Godot;

namespace Ungilded.Combat;

public partial class BillboardSpriteAnimator
{
    private float _standLean = SpriteStand.Upright;
    private float _groundRise;
    private float _nearer;
    private (float Lean, float Floor, float Nearer)? _stood;

    /// <summary>How far the depth of the body turns from its picture towards upright, radians (<see cref="SpriteStand"/>). 0 is the
    /// picture's own depth, for two bodies placed against each other in one plane.</summary>
    public float StandLean
    {
        get => _standLean;
        set
        {
            _standLean = value;
            KeepStand();
        }
    }

    /// <summary>Metres the ground at the feet stands over the floor, for soil whose ridges would hide the boots. 0 is a flat floor.</summary>
    public float GroundRise
    {
        get => _groundRise;
        set
        {
            _groundRise = value;
            KeepStand();
        }
    }

    /// <summary>Metres the body is drawn nearer the camera than it stands, so the walls of a gap don't cover its sides.</summary>
    public float Nearer
    {
        get => _nearer;
        set
        {
            _nearer = value;
            KeepStand();
        }
    }

    private void KeepStand()
    {
        (float Lean, float Floor, float Nearer) now = (_standLean, _standLean > 0f ? _groundRise - Position.Y : SpriteStand.NoFloor, _nearer);
        if (_stood == now) return;
        _stood = now;
        SpriteStand.Set(this, now.Lean, 0f, now.Floor, now.Nearer);
    }

    /// <summary>A world point on the picture, moved along the view to the depth the body has there.</summary>
    public Vector3 OnBody(Vector3 point, out float scale)
    {
        scale = 1f;
        return ResolveCamera() is { } camera ? SpriteStand.OnBody(camera, GlobalPosition + camera.GlobalBasis.Z * _nearer, _standLean, point, out scale) : point;
    }

    public Vector3 OnBody(Vector3 point) => OnBody(point, out _);
}
