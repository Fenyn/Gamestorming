using System.Linq;
using Godot;
using Ungilded.World;

namespace Ungilded.UI;

/// <summary>The drawing of the <see cref="WardMap"/>, north up: the picture of the ward with doors, labels and the party over it.
/// In a house the party is a dot by its door, since the rooms are not turned as the street is.</summary>
public partial class WardMapView : Control
{
    /// <summary>The screen of the field this is a map of.</summary>
    [Export] public string ScreenId { get; set; } = "";

    [Export] public Texture2D Picture { get; set; } = null!;

    /// <summary>The same size as <see cref="Picture"/>, with the light outline of each house the party can be in.</summary>
    [Export] public Texture2D Lit { get; set; } = null!;

    /// <summary>The tile at the top left of the pictures.</summary>
    [Export] public Vector2I Corner { get; set; }
    [Export] public int TilePixels { get; set; } = 24;
    [Export] public float DoorPixels { get; set; } = 7f;
    [Export] public float LinePixels { get; set; } = 2f;
    [Export] public int LabelOutline { get; set; } = 9;

    [Export] public Godot.Collections.Array<MapPlace> Places { get; set; } = new();

    private Node2D _arrow = null!, _dot = null!;
    private FloorPlan? _plan;
    private MapPlace? _inside;

    public override void _Ready()
    {
        _arrow = GetNode<Node2D>("%Arrow");
        _dot = GetNode<Node2D>("%Dot");
        foreach (var place in Places.Where(place => place.Name.Length > 0)) AddLabel(place);
    }

    public bool Covers(FieldSegment field) => field.World.FloorOf.ContainsKey(ScreenId);

    public void Show(FieldSegment field, PartyWalker walker)
    {
        _plan = field.World.Floors[field.World.FloorOf[ScreenId]];
        _inside = Places.FirstOrDefault(place => place.Rooms.Contains(field.ActiveScreen));
        PlaceParty(field.ActiveScreen, walker);
        QueueRedraw();
    }

    private void AddLabel(MapPlace place)
    {
        var label = new Label
        {
            Text = place.Name,
            ThemeTypeVariation = place.LabelStyle,
            HorizontalAlignment = HorizontalAlignment.Center,
            MouseFilter = MouseFilterEnum.Ignore,
        };
        label.AddThemeConstantOverride("outline_size", LabelOutline);
        label.AddThemeColorOverride("font_outline_color", UiColors.Ink);
        if (place.LabelColor.A > 0f) label.AddThemeColorOverride("font_color", place.LabelColor);
        AddChild(label);
        MoveChild(label, 0);
        label.Size = label.GetMinimumSize();
        label.Position = (Pixels(place.Area.GetCenter() + place.LabelOffset) - label.Size / 2f).Round();
    }

    private void PlaceParty(string screen, PartyWalker walker)
    {
        _arrow.Visible = screen == ScreenId;
        _dot.Visible = _inside != null;
        if (_arrow.Visible)
        {
            var offset = _plan!.Offsets[ScreenId];
            _arrow.Position = Pixels(new Vector2(walker.GlobalPosition.X - offset.x, walker.GlobalPosition.Z - offset.y));
            _arrow.Rotation = walker.Facing.Angle() + Mathf.Pi / 2f;
        }
        else if (_inside is { } house)
        {
            var within = house.Area.Grow(-0.6f);
            _dot.Position = Pixels(DoorOf(house).Clamp(within.Position, within.End));
        }
    }

    public override void _Draw()
    {
        if (_plan == null) return;
        DrawTextureRect(Picture, new Rect2(Vector2.Zero, Size), false);
        if (_inside != null)
        {
            var area = _inside.Area.Grow(0.5f);
            var scale = Lit.GetSize() / Size;
            var at = new Rect2(Pixels(area.Position), area.Size * TilePixels);
            DrawTextureRectRegion(Lit, at, new Rect2(at.Position * scale, at.Size * scale));
        }
        foreach (var place in Places.Where(place => place.Door.Length > 0))
        {
            var door = Pixels(DoorOf(place));
            DrawDiamond(door, DoorPixels + LinePixels, UiColors.Ink);
            DrawDiamond(door, DoorPixels, UiColors.MinimapExit);
        }
    }

    private Vector2 DoorOf(MapPlace place)
    {
        var tile = _plan!.Screens[ScreenId].Exits.First(exit => exit.Id == place.Door).Tile;
        return new Vector2(tile.x + 0.5f, tile.y + 0.5f);
    }

    private Vector2 Pixels(Vector2 tile) => (tile - Corner) * TilePixels;

    private void DrawDiamond(Vector2 at, float reach, Color color) => DrawColoredPolygon(
        new[] { at + new Vector2(0, -reach), at + new Vector2(reach, 0), at + new Vector2(0, reach), at + new Vector2(-reach, 0) }, color);
}
