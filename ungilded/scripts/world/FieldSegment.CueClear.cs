using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Puts the words of the key cue by their target on screen: over it, or beside it while someone's body is in the way.</summary>
public partial class FieldSegment
{
    /// <summary>Metres of a body across and up that the words stay off.</summary>
    [Export] public Vector2 CueClearOfHero { get; set; } = new(0.55f, 1.5f);

    /// <summary>Pixels between the target and the words.</summary>
    [Export] public float CueGap { get; set; } = 10f;

    /// <summary>The tallest target the words stand over, metres. They stand beside a taller one, at the cue height.</summary>
    [Export] public float CueTallest { get; set; } = 2.4f;

    private const float SlimBody = 0.6f;

    /// <summary>How far to one side the words stand over their target, as a share of half their width.</summary>
    private const float AsideShare = 0.9f;

    /// <summary>How fast the words slide to another side of their target, per second.</summary>
    [Export] public float CueSlide { get; set; } = 14f;

    private int _cuePlace;
    private Vector2? _cueOffset;

    /// <summary>The next words go straight to their place.</summary>
    private void PlaceAnew() => (_cuePlace, _cueOffset) = (0, null);

    private void PlaceWords()
    {
        if (_cue is not { Showing: true } cue || GetViewport().GetCamera3D() is not { } camera) return;
        var (target, beside) = CueRect(camera);
        var half = cue.TextSize * 0.5f;
        var middle = target.GetCenter();
        float over = target.Position.Y - CueGap - half.Y;
        var bodies = CueBodies().Select(at => ScreenRect(camera, at + Vector3.Up * CueClearOfHero.Y * 0.5f, CueClearOfHero)).ToList();
        var right = new Vector2(target.End.X + CueGap + half.X, middle.Y);
        var home = beside ? right : new Vector2(middle.X, over);
        // Whoever stands in the first place, or else that place itself.
        var inWay = bodies.Where(body => body.Intersects(new Rect2(home - half, half * 2f))).DefaultIfEmpty(new Rect2(home, Vector2.Zero)).Aggregate((all, next) => all.Merge(next));
        var places = new[]
        {
            home,
            new Vector2(middle.X + half.X * AsideShare, over),
            new Vector2(middle.X - half.X * AsideShare, over),
            right,
            new Vector2(target.Position.X - CueGap - half.X, middle.Y),
            new Vector2(inWay.End.X + CueGap + half.X, home.Y),
            new Vector2(inWay.Position.X - CueGap - half.X, home.Y),
            new Vector2(middle.X, target.End.Y + CueGap + half.Y),
        };
        var view = GetViewport().GetVisibleRect();
        float Covered(Vector2 place)
        {
            var words = new Rect2(place - half, half * 2f);
            return bodies.Sum(body => body.Intersection(words).Area) + words.Area - view.Intersection(words).Area;
        }
        if (Covered(places[_cuePlace]) > 0f) _cuePlace = Enumerable.Range(0, places.Length).MinBy(i => (Mathf.Round(Covered(places[i])), places[i].DistanceTo(places[0])));
        var offset = places[_cuePlace] - middle;
        _cueOffset = _cueOffset is { } last ? last.Lerp(offset, 1f - Mathf.Exp(-CueSlide * (float)GetProcessDeltaTime())) : offset;
        cue.PlaceAt(middle + _cueOffset.Value);
    }

    /// <summary>Everyone the words must not cover: the party and the people of the map, but not the one they are for.</summary>
    private IEnumerable<Vector3> CueBodies() => Figures().Concat(_people
        .Where(person => person.Key != _cueOver && person.Value.Actor != null && person.Value.IsVisibleInTree())
        .Select(person => person.Value.GlobalPosition));

    /// <summary>Where the target shows on screen. A label with no target, and one with nothing to light, has a point.
    /// Of a tall model it is the part at the cue height, and the words go beside it.</summary>
    private (Rect2 At, bool Beside) CueRect(Camera3D camera)
    {
        if (_cue!.Flashing || _cueThings.Count == 0 || !_cueThings.All(IsInstanceValid)) return (new Rect2(camera.UnprojectPosition(_cueAt), Vector2.Zero), false);
        if (_cueThings[0] is Combat.BillboardSpriteAnimator sprite)
        {
            var feet = sprite.GetParent<Node3D>().GlobalPosition;
            return (ScreenRect(camera, feet + camera.GlobalBasis.Y * sprite.BodyHeight * 0.5f, new Vector2(SlimBody, sprite.BodyHeight)), false);
        }
        var box = _cueThings.Select(WorldBox).Aggregate((all, next) => all.Merge(next));
        if (box.Size.Y > CueTallest) return (Around(Enumerable.Range(0, 8).Select(i => camera.UnprojectPosition(box.GetEndpoint(i) with { Y = _cueAt.Y }))), true);
        // Each box as the model is turned, since a box along the axes of the world is larger.
        return (Around(_cueThings.SelectMany(thing => Enumerable.Range(0, 8).Select(i => camera.UnprojectPosition(thing.GlobalTransform * thing.GetAabb().GetEndpoint(i))))), false);
    }

    private static Rect2 Around(IEnumerable<Vector2> points)
    {
        var all = points.ToList();
        return all.Aggregate(new Rect2(all[0], Vector2.Zero), (rect, point) => rect.Expand(point));
    }

    private static Rect2 ScreenRect(Camera3D camera, Vector3 middle, Vector2 metres)
    {
        var across = camera.GlobalBasis.X * metres.X * 0.5f;
        var up = camera.GlobalBasis.Y * metres.Y * 0.5f;
        return new Rect2(camera.UnprojectPosition(middle - across + up), Vector2.Zero).Expand(camera.UnprojectPosition(middle + across - up));
    }
}
