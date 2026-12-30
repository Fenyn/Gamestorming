using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>The map of the floor the party is on: the rooms it has seen, the ways out of them, and nothing else.</summary>
public partial class DungeonMap : Control
{
    [Export] public Color Ground { get; set; } = new(0.42f, 0.4f, 0.36f);
    [Export] public Color High { get; set; } = new(0.62f, 0.58f, 0.5f);
    [Export] public Color Water { get; set; } = new(0.2f, 0.34f, 0.44f);
    [Export] public Color Thing { get; set; } = new(0.24f, 0.23f, 0.22f);
    [Export] public Color Way { get; set; } = new(0.3f, 0.29f, 0.27f);
    [Export] public Color ShutWay { get; set; } = new(0.62f, 0.3f, 0.24f);
    [Export] public Color HereLine { get; set; } = new(1f, 0.98f, 0.92f);
    [Export] public Color Words { get; set; } = new(0.9f, 0.86f, 0.78f);
    [Export] public int WordSize { get; set; } = 16;
    [Export] public float Margin { get; set; } = 24f;
    /// <summary>Most pixels a square is drawn at.</summary>
    [Export] public float MostZoom { get; set; } = 10f;
    /// <summary>Elevation at which the ground has the colour <see cref="High"/>.</summary>
    [Export] public int HighAt { get; set; } = 4;

    /// <summary>Squares kept round the rooms for the ways out of them.</summary>
    private const float WayOut = 5f;

    /// <summary>The map in the corner of the screen: no words, and only the icons of <see cref="CornerIcons"/>.</summary>
    [Export] public bool Corner { get; set; }
    /// <summary>Where the map stands when its box is larger, 0 to 1 across and down.</summary>
    [Export] public Vector2 Align { get; set; } = new(0.5f, 0.5f);
    [Export] public float EdgePixels { get; set; } = 2f;

    private DungeonRun? _run;
    /// <summary>The rooms seen. A floor on a grid needs no picture of them.</summary>
    private readonly Dictionary<int, ImageTexture?> _rooms = new();

    public override void _Ready()
    {
        Resized += QueueRedraw;
        if (!Corner) return;
        (Waiting, Done, Unseen, UnseenLine) = (UiColors.MinimapGround, UiColors.MinimapGround, UiColors.Ink, UiColors.MinimapGround);
        (IconColor, HereLine) = (UiColors.Text, UiColors.Text);
    }

    /// <param name="harvest">What a room still has to gather, by its index on the floor.</param>
    public void Show(DungeonRun run, DungeonRooms rooms, System.Func<int, IReadOnlyList<string>> harvest)
    {
        (_run, _harvest) = (run, harvest);
        _rooms.Clear();
        for (int i = 0; i < run.CurrentFloor.Rooms.Length; i++)
            if (run.State(run.Floor, i).Seen) _rooms[i] = run.CurrentFloor.OnGrid ? null : Paint(rooms.Layout(run.Floor, i));
        QueueRedraw();
    }

    private ImageTexture Paint(MapLayout layout)
    {
        using var image = Image.CreateEmpty(layout.Width, layout.Height, false, Image.Format.Rgba8);
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
                image.SetPixel(x, y, layout.GetTile(x, y) switch
                {
                    TileRole.Wall or TileRole.Empty => Colors.Transparent,
                    TileRole.Water => Water,
                    _ when !layout.IsWalkable(x, y) => Thing,
                    _ => Ground.Lerp(High, Mathf.Clamp(layout.GetElevation(x, y) / (float)HighAt, 0f, 1f)),
                });
        return ImageTexture.CreateFromImage(image);
    }

    public override void _Draw()
    {
        if (_run is not { } run) return;
        var floor = run.CurrentFloor;
        if (floor.OnGrid) { DrawGrid(run, floor); return; }
        // Only the rooms seen set the frame, so its size says nothing about the rest.
        if (_rooms.Count == 0) return;
        var marked = run.Marked.Select(DungeonRun.Parse).Where(at => at.Floor == run.Floor).Select(at => at.Room);
        var seen = _rooms.Keys.Union(marked).Select(index => Rect(floor.Rooms[index], Vector2.Zero, 1f)).Aggregate((all, room) => all.Merge(room)).Grow(WayOut);
        float zoom = Mathf.Min(MostZoom, Mathf.Min((Size.X - Margin * 2) / seen.Size.X, (Size.Y - Margin * 2) / seen.Size.Y));
        if (zoom <= 0f) return;
        // Down the map is toward the camera, as in the room.
        var corner = Corner ? (Size - seen.Size * zoom) * Align - seen.Position * zoom : Size / 2f - seen.GetCenter() * zoom;
        Vector2 At(PF2e.Vector2Int square) => corner + new Vector2(square.x + 0.5f, square.y + 0.5f) * zoom;

        for (int i = 0; i < floor.Links.Length; i++)
        {
            var link = floor.Links[i];
            bool a = _rooms.ContainsKey(link.RoomA), b = _rooms.ContainsKey(link.RoomB);
            if (!a && !b || !run.OnMap(run.Floor, i) || link.Path.Length < 2) continue;
            var points = (a ? link.Path : link.Path.Reverse()).Select(At).ToArray();
            var color = run.IsShut(run.Floor, i) ? ShutWay : Way;
            float width = DungeonGenerator.CorridorWidth * zoom * 0.6f;
            // A way into the unknown shows only where it starts.
            if (a && b) DrawPolyline(points, color, width);
            else DrawLine(points[0], points[0].MoveToward(points[1], width * 1.5f), color, width);
        }
        foreach (var (index, texture) in _rooms)
        {
            var rect = Rect(floor.Rooms[index], corner, zoom);
            if (Corner)
                foreach (var side in new[] { Vector2.Up, Vector2.Down, Vector2.Left, Vector2.Right })
                    DrawTextureRect(texture, new Rect2(rect.Position + side * EdgePixels, rect.Size), false, Colors.Black);
            DrawTextureRect(texture, rect, false);
        }
        foreach (string id in run.Marked)
        {
            var (at, index) = DungeonRun.Parse(id);
            if (at != run.Floor || _rooms.ContainsKey(index)) continue;
            var rect = Rect(floor.Rooms[index], corner, zoom);
            DrawRect(rect, Way);
            if (Corner) continue;
            DrawWords(run.OpenedFrom(at, index).Any(held => held.Kind == DungeonLockKind.Key) ? "Key" : "Lever", rect);
        }
        foreach (int index in _rooms.Keys)
        {
            var room = floor.Rooms[index];
            var rect = Rect(room, corner, zoom);
            if (index == run.Room) DrawRect(rect.Grow(3f), HereLine, false, 2f);
            if (Corner)
            {
                DrawPlate(rect, CornerIcons(run, floor, index, IsLeft(run, floor, index)), [], 1f);
                continue;
            }
            string words = RoomWords(run, floor, index);
            if (words.Length > 0) DrawWords(words, rect);
        }
    }

    private void DrawWords(string words, Rect2 room)
    {
        var font = GetThemeDefaultFont();
        var size = font.GetStringSize(words, HorizontalAlignment.Left, -1, WordSize);
        var at = room.GetCenter() + new Vector2(-size.X / 2f, WordSize / 2f - 2f);
        DrawStringOutline(font, at, words, HorizontalAlignment.Left, -1, WordSize, 6, new Color(0.05f, 0.06f, 0.07f));
        DrawString(font, at, words, HorizontalAlignment.Left, -1, WordSize, Words);
    }

    private static Rect2 Rect(DungeonRoom room, Vector2 corner, float zoom)
        => new(corner + new Vector2(room.Origin.x, room.Origin.y) * zoom, new Vector2(room.Width, room.Height) * zoom);

    private static string RoomWords(DungeonRun run, DungeonFloor floor, int index)
    {
        if (index == floor.BossRoom && run.State(run.Floor, index).Cleared) return run.OnLastFloor ? "Way out" : "Stairs down";
        return run.RoleOf(floor.Rooms[index]) switch
        {
            DungeonRole.Entrance => run.Floor == 0 ? "Entrance" : "Stairs up",
            DungeonRole.Boss => "Boss",
            DungeonRole.Treasure => run.State(run.Floor, index).Looted ? "" : "Treasure",
            DungeonRole.Camp => "Camp",
            DungeonRole.Shop => "Merchant",
            DungeonRole.Retraining => "Retraining",
            _ => run.State(run.Floor, index).Foes.Count > 0 ? "Battle" : "",
        };
    }
}
