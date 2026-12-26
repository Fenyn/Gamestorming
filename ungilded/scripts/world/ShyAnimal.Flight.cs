using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Audio;
using TileRole = PF2e.MapGen.TileRole;

namespace Ungilded.World;

/// <summary>How a scared animal gets away: on foot to a refuge where it fades, in whole leaps, or by wing.</summary>
public partial class ShyAnimal
{
    /// <summary>Metres over the ground under which a leap has come down.</summary>
    private const float DownMetres = 0.02f;

    private readonly Dictionary<(StringName Clip, int Picture), float> _lifts = new();
    private Decal _shadow = null!;
    private float _shadowAlpha;
    private Node3D? _next;
    private Vector3 _way;
    private float _left, _faded;

    /// <summary>World Y of its feet as it fed, and the metres it has risen since.</summary>
    private float _level, _risen;
    private int _picture, _leaps;
    private float _leapShare = 1f, _whole, _landing;
    private bool _aloft;

    private void Flee()
    {
        var away = Alarm?._way ?? Flat(GlobalPosition - (_leader?.GlobalPosition ?? GlobalPosition)).Normalized();
        if (Refuges.MaxBy(r => Flat(r.GlobalPosition - GlobalPosition).Normalized().Dot(away)) is not { } refuge) return;
        _level = GlobalPosition.Y;
        Head(refuge);
        if (Leaps) CountLeaps(refuge);
        bool starts = _actor!.Sprite.PicturesIn(StartClip) > 0;
        Show(starts ? State.Start : State.Flee, starts ? StartClip : FleeClip);
        _picture = -1;
        if (RaiseAlarm()) Sound(FleeSound);
        if (Waterline != null) Waterline.Visible = false;
        if (OnWater) Ring();
    }

    private void Ring()
    {
        if (RingScene?.Instantiate<WaterRing>() is not { } ring) return;
        GetParent().AddChild(ring);
        ring.GlobalPosition = GlobalPosition;
    }

    private void Sound(string name)
    {
        if (name.Length > 0) SoundBoard.Instance?.Play(name, FleeSoundDb);
    }

    private void Head(Node3D point)
    {
        _way = Flat(point.GlobalPosition - GlobalPosition);
        _left = _way.Length();
        _way = _way.Normalized();
        _next = point.GetChildOrNull<Marker3D>(0);
        _actor!.Face(new Vector2(_way.X, _way.Z));
    }

    /// <summary>Whole leaps to the refuge, each a little longer or shorter than drawn.</summary>
    private void CountLeaps(Node3D refuge)
    {
        float leap = Pixels(FleeClip, "dx").Sum() * PixelMetres;
        if (leap <= 0f) return;
        _leaps = Mathf.Max(1, Mathf.RoundToInt(_left / leap));
        _leapShare = _left / (_leaps * leap);
        _whole = _left;
        _landing = refuge.GlobalPosition.Y;
    }

    private void Run(float delta)
    {
        var sprite = _actor!.Sprite;
        bool over = sprite.ClipOver || Leaps && sprite.DrawnFrame < _picture;
        if (over && (_state == State.Start || Leaps))
        {
            Take(sprite.PicturesIn(sprite.DrawnClip ?? "") - 1);
            if (_state == State.Flee && --_leaps <= 0)
            {
                Leave();
                return;
            }
            // A clip that is held already does not start again by itself.
            if (_state == State.Flee) sprite.HoldPose(FeedClip, stays: true);
            Show(State.Flee, FleeClip);
            sprite.CastShadow = GeometryInstance3D.ShadowCastingSetting.On;
            _picture = -1;
        }
        var clip = sprite.DrawnClip ?? "";
        int picture = sprite.DrawnFrame;
        if (StepsByPicture(clip)) Take(picture);
        else
        {
            if (_picture < 0 && Rises(clip)) Take(0);
            Go(Pace(clip, picture, "dx") * delta, Pace(clip, picture, "dy") * delta);
        }
        float lift = _lifts.GetValueOrDefault((clip, picture));
        ShadeGround(Flies ? _risen : _risen + lift, 1f);
        if (Leaps) EndLeap(_risen + lift);
        else if (Flies) EndClimb(delta);
        else if (_next != null)
        {
            if (_left <= 0f) Head(_next);
        }
        else if (_faded > 0f || _left <= Pace(clip, picture, "dx") * FadeSeconds) Fade(delta);
    }

    /// <summary>Move on by <paramref name="along"/> and <paramref name="up"/> metres.</summary>
    private void Go(float along, float up)
    {
        _left -= along;
        _risen += up;
        var at = GlobalPosition + _way * along;
        if (Leaps) at.Y = Mathf.Lerp(_landing, _level, _whole > 0f ? Mathf.Clamp(_left / _whole, 0f, 1f) : 0f) + _risen;
        else if (Flies) at.Y = _level + _risen;
        else if (_ground?.HeightAt(at) is { } floor && Mathf.Abs(floor - at.Y) < StepMetres) at.Y = floor;
        GlobalPosition = at;
    }

    /// <summary>Take-offs and leaps move with each new picture, because their art shifts on the canvas between two pictures.</summary>
    private bool StepsByPicture(StringName clip) => Rises(clip) && (_state == State.Start || Leaps);

    private bool Rises(StringName clip) => Pixels(clip, "dy").Length > 0;

    /// <summary>Move by the travel of every picture up to <paramref name="picture"/> that has not been counted yet.</summary>
    private void Take(int picture)
    {
        var clip = _actor!.Sprite.DrawnClip ?? "";
        if (!Rises(clip)) return;
        var (dx, dy) = (Pixels(clip, "dx"), Pixels(clip, "dy"));
        while (_picture < picture && _picture + 1 < dx.Length)
        {
            _picture++;
            Go(dx[_picture] * PixelMetres * _leapShare, dy[_picture] * PixelMetres);
        }
    }

    private void EndLeap(float up)
    {
        if (up > DownMetres * 2f) _aloft = true;
        else if (_aloft && up <= DownMetres)
        {
            _aloft = false;
            if (_leaps == 1) Leave();
        }
    }

    private void EndClimb(float delta)
    {
        if (_next != null && _left <= 0f) Head(_next);
        // Its tail is the last of it to leave the picture.
        if (GetViewport().GetCamera3D()?.IsPositionInFrustum(GlobalPosition - _way * ShadowSize.X) == false) Leave();
        else if (_faded > 0f || _risen >= HighMetres) Fade(delta);
    }

    private void Fade(float delta)
    {
        _faded += delta / FadeSeconds;
        _actor!.Sprite.SetUnseen(Mathf.Min(_faded, 1f));
        ShadeGround(_risen, Mathf.Max(0f, 1f - _faded));
        if (_faded >= 1f) Leave();
    }

    private void Leave()
    {
        _state = State.Gone;
        Visible = false;
        if (Leaps) Ring();
        if (FirstGone()) Sound(GoneSound);
    }

    /// <summary>The dark patch stays on the ground while the body is <paramref name="lift"/> metres up. Water takes none
    /// from a bird or a frog.</summary>
    private void ShadeGround(float lift, float seen)
    {
        float scale = Mathf.Max(0.2f, 1f - ShadowShrink * lift);
        _shadow.Size = new Vector3(ShadowSize.X * scale, _shadow.Size.Y, ShadowSize.Y * scale);
        bool wet = _ground == null ? OnWater : _ground.RoleAt(GlobalPosition) is TileRole.Water;
        if (Flies || Leaps) seen *= wet ? 0f : Mathf.Clamp(1f - lift / ShadowHighMetres, 0f, 1f);
        _shadow.Modulate = _shadow.Modulate with { A = _shadowAlpha * seen };
        if (!(Flies || Leaps) || _state < State.Start) return;
        _shadow.Position = Vector3.Up * ((Leaps || wet || _ground == null ? GlobalPosition.Y - _risen : _ground.HeightAt(GlobalPosition)) - GlobalPosition.Y);
    }

    /// <summary>Metres from the ground line of a picture up to its lowest pixel.</summary>
    private float Lift(Texture2D picture) => picture.GetImage() is { } image && Definition is { } art
        ? (image.GetHeight() - art.FootMarginPixels - image.GetUsedRect().End.Y) * art.PixelSize : 0f;

    private float PixelMetres => Definition?.PixelSize ?? 0f;

    /// <summary>One list of <see cref="Travel"/>, or an empty one.</summary>
    private float[] Pixels(StringName clip, string what)
    {
        if (_travel.TryGetValue((clip, what), out var known)) return known;
        var found = Travel?.Data.AsGodotDictionary() is { } clips && clips.TryGetValue(clip.ToString(), out var entry)
            && entry.AsGodotDictionary().TryGetValue(what, out var list) ? list.AsFloat32Array() : System.Array.Empty<float>();
        return _travel[(clip, what)] = found;
    }
    private readonly Dictionary<(StringName Clip, string What), float[]> _travel = new();

    /// <summary>Metres a second while picture <paramref name="picture"/> of <paramref name="clip"/> shows: the way to the next one.</summary>
    private float Pace(StringName clip, int picture, string what)
    {
        var (ms, moved) = (Pixels(clip, "ms"), Pixels(clip, what));
        if (picture >= ms.Length || moved.Length == 0) return 0f;
        float pixels = clip == StartClip ? moved[Mathf.Min(picture + 1, moved.Length - 1)] : moved[(picture + 1) % moved.Length];
        return pixels * PixelMetres * 1000f / ms[picture];
    }
}
