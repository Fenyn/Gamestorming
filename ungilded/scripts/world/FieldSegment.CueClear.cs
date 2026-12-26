using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Keeps the key cue of a made room off the party: it stands over its thing, or beside it while a hero is in the way.</summary>
public partial class FieldSegment
{
    /// <summary>Metres of a hero across and up that the cue stays off.</summary>
    [Export] public Vector2 CueClearOfHero { get; set; } = new(1.1f, 1.5f);

    /// <summary>Metres between the thing and a cue beside it.</summary>
    [Export] public float CueSideGap { get; set; } = 0.5f;

    private int _cuePlace;

    private void KeepCueClear()
    {
        if (MadeRooms == null || _cue is not { Visible: true, Flashing: false } cue || _cueOver is not StorySpot { IsExamined: true } spot
            || GetViewport().GetCamera3D() is not { } camera) return;
        var right = camera.GlobalBasis.X;
        var rise = CueRise(spot);
        float side = cue.TextMetres.X * 0.5f + CueSideGap;
        var places = new[] { rise, rise * 0.5f + right * side, rise * 0.5f - right * side, rise + Vector3.Up * 0.9f, Vector3.Down * 0.6f };
        var heroes = Figures().Select(at => ScreenRect(camera, at + Vector3.Up * CueClearOfHero.Y * 0.5f, CueClearOfHero)).ToList();
        float Covered(Vector3 place) => heroes.Sum(hero => hero.Intersection(ScreenRect(camera, _cueAt + place, cue.TextMetres)).Area);
        if (Covered(places[_cuePlace]) > 0f) _cuePlace = Enumerable.Range(0, places.Length).MinBy(i => Covered(places[i]));
        cue.GlobalPosition = _cueAt + places[_cuePlace];
    }

    private static Rect2 ScreenRect(Camera3D camera, Vector3 middle, Vector2 metres)
    {
        var across = camera.GlobalBasis.X * metres.X * 0.5f;
        var up = camera.GlobalBasis.Y * metres.Y * 0.5f;
        return new Rect2(camera.UnprojectPosition(middle - across + up), Vector2.Zero).Expand(camera.UnprojectPosition(middle + across - up));
    }
}
