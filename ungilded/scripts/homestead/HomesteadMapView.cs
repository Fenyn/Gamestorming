using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>The drawing of the <see cref="HomesteadMapScreen"/>, north up: the painted sheet with the names and the party over it.</summary>
public partial class HomesteadMapView : Control
{
    /// <summary>The middle of the sheet, in tiles of the grid the maps share: the middle of what the party has seen.</summary>
    public Vector2I Middle { get; set; }

    /// <summary>Screen pixels to a pixel of the drawing.</summary>
    [Export] public int ArtScale { get; set; } = 2;

    /// <summary>The names of the maps, with the screen each stands for in Rooms and the offset from the middle of it.</summary>
    [Export] public Godot.Collections.Array<MapPlace> Places { get; set; } = new();
    [Export] public StringName MarkStyle { get; set; } = "";
    [Export] public int LabelOutline { get; set; } = 9;
    [Export] public int SmallOutline { get; set; } = 6;

    /// <summary>Clear pixels between a name and anything else.</summary>
    [Export] public Vector2 Gap { get; set; } = new(12f, 2f);

    private readonly List<Rect2> _taken = new();
    private TextureRect _picture = null!;
    private Control _names = null!;
    private Node2D _arrow = null!;

    private int TilePixels => HomesteadPainter.Tile * ArtScale;

    public override void _Ready()
    {
        _picture = GetNode<TextureRect>("%Picture");
        _names = GetNode<Control>("%Names");
        _arrow = GetNode<Node2D>("%Arrow");
    }

    /// <summary>The part of the grid the sheet covers.</summary>
    public Rect2I Area
    {
        get
        {
            var size = (Vector2I)(Size / TilePixels);
            return new Rect2I(Middle - size / 2, size);
        }
    }

    public void Show(HomesteadSheet sheet, MapMarks marks, FieldSegment field, PartyWalker walker)
    {
        _picture.Texture = ImageTexture.CreateFromImage(new HomesteadPainter(sheet, marks).Paint());
        // A window that is no whole number of tiles wide leaves an edge, so the art keeps its scale.
        _picture.Size = sheet.Area.Size * TilePixels;
        foreach (var old in _names.GetChildren())
        {
            _names.RemoveChild(old);
            old.QueueFree();
        }
        _arrow.Position = Pixels(new Vector2(walker.GlobalPosition.X, walker.GlobalPosition.Z));
        _arrow.Rotation = walker.Facing.Angle() + Mathf.Pi / 2f;
        _taken.Clear();
        _taken.Add(new Rect2(_arrow.Position, Vector2.Zero).Grow(16f));
        _taken.AddRange(sheet.Marks.Where(mark => mark.Mark.Length > 0).Select(mark => Drawn(mark, marks)));
        foreach (var place in Places)
        {
            var plan = field.World.PlanOf(place.Rooms[0]);
            var map = sheet.Maps.FirstOrDefault(map => map.Position == new Vector2I(plan.Offsets[place.Rooms[0]].x, plan.Offsets[place.Rooms[0]].y));
            if (!map.HasArea()) continue;
            var label = MapLabels.Make(place.Name, place.LabelStyle, LabelOutline, place.LabelColor);
            Put(label, Around(Pixels(map.GetCenter() + place.LabelOffset), Vector2.Zero));
        }
        foreach (var mark in sheet.Marks.Where(mark => mark.Title.Length > 0))
        {
            var label = MapLabels.Make(mark.Title, MarkStyle, SmallOutline);
            var half = mark.Mark.Length > 0 ? Drawn(mark, marks).Size / 2f : Vector2.One * TilePixels;
            Put(label, Around(Pixels(mark.At), half));
        }
    }

    private Rect2 Drawn(SheetMark mark, MapMarks marks)
    {
        var size = (Vector2)marks.SizeOf(mark.Mark) * ArtScale;
        return new Rect2(Pixels(mark.At) - size / 2f, size);
    }

    private Vector2 Pixels(Vector2 tile) => (tile - Area.Position) * TilePixels;

    /// <summary>Where a name can stand, best first: under the thing, over it, beside it, then farther off.</summary>
    /// <param name="half">Half the size of the thing it names.</param>
    private static IEnumerable<(Vector2 At, Vector2 Side)> Around(Vector2 middle, Vector2 half)
    {
        if (half == Vector2.Zero) yield return (middle, Vector2.Zero);
        for (float off = 0f; off <= 160f; off += 8f)
            foreach (var side in new[] { Vector2.Down, Vector2.Up, Vector2.Right, Vector2.Left }) yield return (middle + side * (half + Vector2.One * off), side);
    }

    private void Put(Label label, IEnumerable<(Vector2 At, Vector2 Side)> spots)
    {
        _names.AddChild(label);
        var size = label.Size = label.GetMinimumSize();
        var sheet = new Rect2(Vector2.Zero, Size);
        Rect2 At((Vector2 At, Vector2 Side) spot) => new((spot.At + spot.Side * size / 2f - size / 2f).Round(), size);
        var places = spots.Select(At).ToArray();
        var free = places.FirstOrDefault(place => sheet.Encloses(place) && !_taken.Any(other => other.Intersects(place.GrowIndividual(Gap.X, Gap.Y, Gap.X, Gap.Y))), places[0]);
        label.Position = free.Position;
        _taken.Add(free);
    }
}
