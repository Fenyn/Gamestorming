using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Terrain;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.UI;

/// <summary>The map in the corner of the field: the ground the party has been near, the ways out of it and the party. Up on the
/// map is up on the screen. The host calls <see cref="Track"/> each frame.</summary>
public partial class Minimap : CanvasLayer
{
    /// <summary>Screens that never show it: single rooms.</summary>
    [Export] public string[] Without { get; set; } = Array.Empty<string>();

    /// <summary>Tiles round the party that are uncovered under the sky, and between walls.</summary>
    [Export] public float OpenRadius { get; set; } = 14f;
    [Export] public float WalledRadius { get; set; } = 8f;

    /// <summary>The most pixels a whole floor may take. A tile is as many whole pixels as fit, within <see cref="TilePixels"/>.</summary>
    [Export] public Vector2 Room { get; set; } = new(250, 200);
    [Export] public Vector2I TilePixels { get; set; } = new(3, 5);

    /// <summary>How solid the ground is, 0 to 1.</summary>
    [Export] public float Opacity { get; set; } = 0.88f;
    [Export] public int LinePixels { get; set; } = 2;
    [Export] public int ExitPixels { get; set; } = 4;
    [Export] public float FadeSeconds { get; set; } = 0.15f;

    private const float TurnStep = Mathf.Pi / 4f;

    private Control _root = null!;
    private TextureRect _map = null!;
    private Node2D _party = null!;
    private FloorPlan? _plan;
    private WorldState? _state;
    private MinimapGround _ground = null!;
    private PF2eVec _tile;
    private float _turn;
    private bool _leaveOpen, _openAir;
    private int _scale;
    private Rect2 _bounds;

    public override void _Ready()
    {
        _root = GetNode<Control>("%Root");
        _map = GetNode<TextureRect>("%Map");
        _party = GetNode<Node2D>("%Party");
        _root.Modulate = Colors.Transparent;
        Hide();
    }

    /// <summary>Show the floor the party is on, or nothing for a null <paramref name="field"/>.</summary>
    public void Track(FieldSegment? field, double delta)
    {
        bool shown = field?.Party.Walker != null && !field.Floor.Plan.Screens.Keys.Any(Without.Contains);
        if (shown) Follow(field!, field!.Party.Walker!);
        float alpha = Mathf.MoveToward(_root.Modulate.A, shown ? 1f : 0f, (float)delta / FadeSeconds);
        _root.Modulate = new Color(1f, 1f, 1f, alpha);
        Visible = alpha > 0f;
    }

    private void Follow(FieldSegment field, PartyWalker walker)
    {
        var tile = GridSpace.WorldToGrid(walker.GlobalPosition);
        float turn = field.Camera.Turning ? _turn : Mathf.Round(Mathf.DegToRad(field.Camera.Yaw) / TurnStep) * TurnStep;
        bool fresh = field.Floor.Plan != _plan || field.State != _state;
        if (fresh)
        {
            (_plan, _state) = (field.Floor.Plan, field.State);
            _openAir = OpenAir.Is(_plan.Screens.Values.First().BiomeId);
            _ground = new MinimapGround(_plan, _state);
        }
        bool draw = fresh || !Mathf.IsEqualApprox(turn, _turn) || field.LeaveOpen != _leaveOpen;
        (_turn, _leaveOpen) = (turn, field.LeaveOpen);
        if (fresh || tile != _tile)
            draw |= _ground.Uncover(tile, _openAir ? OpenRadius : WalledRadius, ShutExits(field));
        _tile = tile;
        if (draw) Draw();

        var at = walker.GlobalPosition;
        _party.Position = (Turned(new Vector2(at.X - _plan!.Origin.x, at.Z - _plan.Origin.y)) - _bounds.Position) * _scale;
        _party.Rotation = Mathf.Round((walker.Facing.Angle() + Mathf.Pi / 2f + _turn) / TurnStep) * TurnStep;
    }

    private HashSet<(int X, int Y)> ShutExits(FieldSegment field) => _plan!.Links
        .Where(l => field.Rules.IsGated(l.FromScreen, l.FromExit)).Select(l => ExitTile(l)).ToHashSet();

    private (int X, int Y) ExitTile(SegmentLink link)
    {
        var tile = _plan!.Merged(_plan.ExitTile(link.FromScreen, link.FromExit));
        return (tile.x, tile.y);
    }

    /// <summary>A point of the floor, in tiles, as the camera's turn puts it on the screen.</summary>
    private Vector2 Turned(Vector2 tiles) => tiles.Rotated(_turn);

    private void Draw()
    {
        _bounds = Bounds();
        _scale = Mathf.Clamp((int)Mathf.Min(Room.X / _bounds.Size.X, Room.Y / _bounds.Size.Y), TilePixels.X, TilePixels.Y);
        int pad = LinePixels + ExitPixels;
        var size = new Vector2I(Mathf.CeilToInt(_bounds.Size.X * _scale), Mathf.CeilToInt(_bounds.Size.Y * _scale)) + Vector2I.One * (2 * pad);
        var picture = PaintGround(size.X, size.Y, pad);
        foreach (var link in _plan!.Links.Where(MarksExit))
        {
            var (x, y) = ExitTile(link);
            if (_ground.Explored(x, y)) PaintExit(picture, size.X, size.Y, (Vector2I)((Turned(new Vector2(x + 0.5f, y + 0.5f)) - _bounds.Position) * _scale) + Vector2I.One * pad);
        }
        _map.Texture = ImageTexture.CreateFromImage(Image.CreateFromData(size.X, size.Y, false, Image.Format.Rgba8, picture));
        _map.Size = size;
        _map.Position = -Vector2.One * pad;
        (_root.OffsetLeft, _root.OffsetTop) = (_root.OffsetRight - _bounds.Size.X * _scale, _root.OffsetBottom - _bounds.Size.Y * _scale);
    }

    /// <summary>A way between two rooms that both show needs no mark, and neither does a way out that is still shut to the story.</summary>
    private bool MarksExit(SegmentLink link) => link.Kind != SegmentLinkKind.Seam && (link.Kind != SegmentLinkKind.Leave || _leaveOpen);

    /// <summary>The open ground of the whole floor, turned, so the map keeps its place while it is uncovered.</summary>
    private Rect2 Bounds()
    {
        Rect2? all = null;
        foreach (var (x, y) in _ground.Tiles())
        {
            if (_ground.At(x, y) == MinimapTile.Solid) continue;
            var tile = new Rect2(Turned(new Vector2(x + 0.5f, y + 0.5f)) - Vector2.One * 0.5f, Vector2.One);
            all = all?.Merge(tile) ?? tile;
        }
        return all ?? new Rect2(0, 0, 1, 1);
    }

    private byte[] PaintGround(int width, int height, int pad)
    {
        var picture = new byte[width * height * 4];
        var strength = new float[_ground.Width, _ground.Height];
        foreach (var (x, y) in _ground.Tiles()) strength[x, y] = Strength(x, y);
        var pixels = new float[width, height];
        var (across, down) = (new Vector2(1f, 0f).Rotated(-_turn) / _scale, new Vector2(0f, 1f).Rotated(-_turn) / _scale);
        var corner = (new Vector2(0.5f - pad, 0.5f - pad) / _scale + _bounds.Position).Rotated(-_turn);
        var colors = new[] { UiColors.Ink, UiColors.MinimapGround, UiColors.MinimapRoad, UiColors.MinimapWater };
        var kinds = new MinimapTile[width, height];
        for (int py = 0; py < height; py++)
            for (int px = 0; px < width; px++)
            {
                var at = corner + across * px + down * py;
                var (x, y) = (Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Y));
                kinds[px, py] = _ground.At(x, y);
                if (kinds[px, py] == MinimapTile.Solid) continue;
                pixels[px, py] = strength[x, y];
                Paint(picture, width, px, py, colors[(int)kinds[px, py]], strength[x, y] * Opacity);
            }
        for (int py = 0; py < height; py++)
            for (int px = 0; px < width; px++)
            {
                if (kinds[px, py] != MinimapTile.Solid) continue;
                float near = 0f;
                for (int y = Math.Max(0, py - LinePixels); y <= Math.Min(height - 1, py + LinePixels); y++)
                    for (int x = Math.Max(0, px - LinePixels); x <= Math.Min(width - 1, px + LinePixels); x++) near = Math.Max(near, pixels[x, y]);
                Paint(picture, width, px, py, colors[0], near * Opacity);
            }
        return picture;
    }

    private static void Paint(byte[] picture, int width, int x, int y, Color color, float alpha)
    {
        if (alpha <= 0f) return;
        int at = (y * width + x) * 4;
        (picture[at], picture[at + 1], picture[at + 2], picture[at + 3]) = ((byte)color.R8, (byte)color.G8, (byte)color.B8, (byte)(alpha * 255f));
    }

    /// <summary>0 for what is covered or solid. Ground beside covered ground is faint, so the uncovered part has a soft edge.</summary>
    private float Strength(int x, int y)
    {
        if (_ground.At(x, y) == MinimapTile.Solid || !_ground.Explored(x, y)) return 0f;
        for (int reach = 1; reach <= 2; reach++)
            for (int ny = y - reach; ny <= y + reach; ny++)
                for (int nx = x - reach; nx <= x + reach; nx++)
                    if (_ground.At(nx, ny) != MinimapTile.Solid && !_ground.Explored(nx, ny)) return reach / 3f;
        return 1f;
    }

    private void PaintExit(byte[] picture, int width, int height, Vector2I at)
    {
        int line = ExitPixels + LinePixels;
        for (int y = -line; y <= line; y++)
            for (int x = -line; x <= line; x++)
            {
                int off = Math.Abs(x) + Math.Abs(y);
                var spot = at + new Vector2I(x, y);
                if (off > line || spot.X < 0 || spot.Y < 0 || spot.X >= width || spot.Y >= height) continue;
                Paint(picture, width, spot.X, spot.Y, off > ExitPixels ? UiColors.Ink : UiColors.MinimapExit, 1f);
            }
    }
}
