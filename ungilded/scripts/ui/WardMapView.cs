using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.UI;

/// <summary>The drawing of the <see cref="WardMap"/>, north up: houses, streets, doors, labels and the party. In a house the
/// party is a dot by its door, since the rooms are not turned as the street is.</summary>
public partial class WardMapView : Control
{
    /// <summary>The screen of the field this is a map of.</summary>
    [Export] public string ScreenId { get; set; } = "";

    [Export] public Godot.Collections.Array<MapPlace> Places { get; set; } = new();

    /// <summary>Houses with no name, in tiles.</summary>
    [Export] public Godot.Collections.Array<Rect2> Houses { get; set; } = new();
    [Export] public Rect2 OuterWall { get; set; }

    /// <summary>Tiles across and down, and the pixels of one.</summary>
    [Export] public Vector2I Tiles { get; set; }
    [Export] public int TilePixels { get; set; } = 21;
    [Export] public float DoorPixels { get; set; } = 7f;
    [Export] public float LinePixels { get; set; } = 2f;

    [Export] public Color HouseColor { get; set; }
    [Export] public Color PlaceColor { get; set; }
    [Export] public Color OpenColor { get; set; }
    [Export] public Color WallColor { get; set; }

    [Export] public StringName OpenLabel { get; set; } = "";
    [Export] public StringName PlaceLabel { get; set; } = "";

    private readonly List<(MapPlace Place, Vector2 Door)> _doors = new();
    private readonly List<(MapPlace Place, Label Label)> _labels = new();
    private Node2D _arrow = null!, _dot = null!;
    private FloorPlan _plan = null!;
    private MinimapGround _ground = null!;
    private MapPlace? _inside;

    public override void _Ready()
    {
        CustomMinimumSize = Tiles * TilePixels;
        _arrow = GetNode<Node2D>("%Arrow");
        _dot = GetNode<Node2D>("%Dot");
        foreach (var place in Places.Where(place => place.Name.Length > 0))
        {
            var label = new Label
            {
                Text = place.Name,
                HorizontalAlignment = HorizontalAlignment.Center,
                MouseFilter = MouseFilterEnum.Ignore,
            };
            AddChild(label);
            MoveChild(label, 0);
            _labels.Add((place, label));
        }
    }

    public bool Covers(FieldSegment field) => field.World.FloorOf.ContainsKey(ScreenId);

    public void Show(FieldSegment field, PartyWalker walker)
    {
        _plan = field.World.Floors[field.World.FloorOf[ScreenId]];
        _ground = new MinimapGround(_plan, field.State);
        FindDoors(field.State);
        _inside = Places.FirstOrDefault(place => place.Rooms.Contains(field.ActiveScreen));
        foreach (var (place, label) in _labels)
        {
            label.ThemeTypeVariation = Opens(place) ? OpenLabel : PlaceLabel;
            label.Size = label.GetMinimumSize();
            label.Position = ((place.Area.GetCenter() + place.LabelOffset) * TilePixels - label.Size / 2f).Round();
        }
        PlaceParty(field.ActiveScreen, walker);
        QueueRedraw();
    }

    private void FindDoors(WorldState state)
    {
        _doors.Clear();
        var screen = _plan.Screens[ScreenId];
        var seen = state.ExploredOf(ScreenId, screen.Layout.Width, screen.Layout.Height);
        foreach (var place in Places.Where(place => place.Door.Length > 0))
        {
            var tile = screen.Exits.First(exit => exit.Id == place.Door).Tile;
            if (!place.DoorHidden || seen.Has(tile.x, tile.y)) _doors.Add((place, new Vector2(tile.x + 0.5f, tile.y + 0.5f)));
        }
    }

    private bool Opens(MapPlace place) => _doors.Any(door => door.Place == place);

    private void PlaceParty(string screen, PartyWalker walker)
    {
        _arrow.Visible = screen == ScreenId;
        _dot.Visible = _inside != null;
        if (_arrow.Visible)
        {
            var offset = _plan.Offsets[ScreenId];
            _arrow.Position = new Vector2(walker.GlobalPosition.X - offset.x, walker.GlobalPosition.Z - offset.y) * TilePixels;
            _arrow.Rotation = walker.Facing.Angle() + Mathf.Pi / 2f;
        }
        else if (_inside is { } house)
        {
            var tile = _plan.Screens[ScreenId].Exits.First(exit => exit.Id == house.Door).Tile;
            var within = house.Area.Grow(-1f);
            _dot.Position = new Vector2(tile.x + 0.5f, tile.y + 0.5f).Clamp(within.Position, within.End) * TilePixels;
        }
    }

    public override void _Draw()
    {
        if (_plan == null) return;
        DrawRect(Pixels(OuterWall), WallColor);
        foreach (var house in Houses) DrawHouse(house, HouseColor);
        for (int y = 0; y < Tiles.Y; y++)
            for (int x = 0; x < Tiles.X; x++)
            {
                var merged = _plan.Merged(_plan.Global(ScreenId, new PF2eVec(x, y)));
                var kind = _ground.At(merged.x, merged.y);
                if (kind == MinimapTile.Solid) continue;
                DrawRect(Pixels(new Rect2(x, y, 1, 1)), kind == MinimapTile.Water ? UiColors.MinimapWater : UiColors.MinimapGround);
            }
        foreach (var place in Places.Where(place => place.Drawn)) DrawHouse(place.Area, place.Name.Length == 0 ? HouseColor : Opens(place) ? OpenColor : PlaceColor);
        if (_inside != null) DrawRect(Pixels(_inside.Area), UiColors.Accent, false, LinePixels * 2f);
        foreach (var (_, door) in _doors)
        {
            DrawDiamond(door * TilePixels, DoorPixels + LinePixels, UiColors.Ink);
            DrawDiamond(door * TilePixels, DoorPixels, UiColors.MinimapExit);
        }
        foreach (var (place, label) in _labels.Where(found => found.Place.Way != Vector2.Zero)) DrawWay(place, label);
    }

    private Rect2 Pixels(Rect2 tiles) => new(tiles.Position * TilePixels, tiles.Size * TilePixels);

    private void DrawHouse(Rect2 tiles, Color color) => DrawRect(Pixels(tiles).Grow(-LinePixels / 2f), color);

    private void DrawDiamond(Vector2 at, float reach, Color color) => DrawColoredPolygon(
        new[] { at + new Vector2(0, -reach), at + new Vector2(reach, 0), at + new Vector2(0, reach), at + new Vector2(-reach, 0) }, color);

    private void DrawWay(MapPlace place, Label label)
    {
        var way = place.Way.Normalized();
        var side = way.Orthogonal() * DoorPixels * 1.5f;
        var tip = label.Position + label.Size / 2f + way * (label.Size.Y / 2f + DoorPixels * 2f);
        DrawColoredPolygon(new[] { tip, tip - way * DoorPixels * 1.5f + side, tip - way * DoorPixels * 1.5f - side }, UiColors.TextDim);
    }
}
