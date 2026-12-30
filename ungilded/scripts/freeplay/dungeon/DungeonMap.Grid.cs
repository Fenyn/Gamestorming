using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>A floor on a grid: a square for each room, two for a double one, joined where their doors meet. Rooms the party has been in show
/// their name. Those next to them show only what waits there.</summary>
public partial class DungeonMap
{
    [ExportGroup("Grid")]
    [Export] public Vector2 CellSize { get; set; } = new(148f, 96f);
    /// <summary>Pixels between two rooms.</summary>
    [Export] public float Gap { get; set; } = 14f;
    [Export] public float DoorWidth { get; set; } = 24f;
    [Export] public int NameSize { get; set; } = 14;
    /// <summary>Pixels of a square of an icon.</summary>
    [Export] public int IconZoom { get; set; } = 2;
    [Export] public Color Waiting { get; set; } = new(0.36f, 0.35f, 0.33f);
    [Export] public Color Done { get; set; } = new(0.21f, 0.21f, 0.205f);
    [Export] public Color Unseen { get; set; } = new(0.13f, 0.135f, 0.14f);
    [Export] public Color UnseenLine { get; set; } = new(0.36f, 0.35f, 0.33f);
    [Export] public Color IconColor { get; set; } = new(0.93f, 0.92f, 0.88f);
    /// <summary>How much of an icon or a name is left once a room has nothing more to do.</summary>
    [Export] public float Faded { get; set; } = 0.35f;
    [Export] public Texture2D FightIcon { get; set; } = null!;
    [Export] public Texture2D BossIcon { get; set; } = null!;
    [Export] public Texture2D ChestIcon { get; set; } = null!;
    [Export] public Texture2D StairsIcon { get; set; } = null!;
    [Export] public Texture2D SecretIcon { get; set; } = null!;
    [Export] public ItemIconCatalog HarvestIcons { get; set; } = null!;

    private const int IconSquares = 16;

    private Func<int, IReadOnlyList<string>> _harvest = _ => [];
    private readonly Dictionary<string, Texture2D> _items = new();

    private void DrawGrid(DungeonRun run, DungeonFloor floor)
    {
        bool Seen(int room) => _rooms.ContainsKey(room);
        var links = floor.Links.Where((link, i) => run.OnMap(run.Floor, i) && (Seen(link.RoomA) || Seen(link.RoomB))).ToList();
        // Only what the party knows sets the frame, so its size says nothing about the rest.
        var known = links.SelectMany(link => new[] { link.RoomA, link.RoomB }).Concat(_rooms.Keys).ToHashSet();
        if (known.Count == 0) return;
        var frame = known.Select(room => Cells(floor.Rooms[room])).Aggregate((all, room) => all.Merge(room));
        var cell = CellSize * Mathf.Min(1f, Mathf.Min((Size.X - Margin * 2f) / (frame.Size.X * CellSize.X), (Size.Y - Margin * 2f) / (frame.Size.Y * CellSize.Y)));
        if (Corner) cell = CellSize;
        if (cell.X <= Gap || cell.Y <= Gap) return;
        var corner = (Corner ? InView(frame, Cells(floor.Rooms[run.Room]).GetCenter(), cell) : Size / 2f - frame.GetCenter() * cell).Round();
        Rect2 Plate(int room) => new Rect2(corner + Cells(floor.Rooms[room]).Position * cell, Cells(floor.Rooms[room]).Size * cell).Grow(-Gap / 2f);

        if (Corner)
            foreach (int room in known) DrawRect(Plate(room).Grow(EdgePixels), UiColors.Ink);
        foreach (var link in links)
        {
            var door = floor.Rooms[link.RoomA].Doors[link.DoorA];
            var way = RoomWalk.Out(door.Exit);
            var from = floor.Rooms[link.RoomA].Cell + door.Cell;
            var middle = corner + new Vector2(from.x + 0.5f + way.x * 0.5f, from.y + 0.5f + way.y * 0.5f) * cell;
            var size = way.x != 0 ? new Vector2(Gap + 2f, DoorWidth) : new Vector2(DoorWidth, Gap + 2f);
            if (Corner) DrawRect(new Rect2(middle - size / 2f, size).Grow(EdgePixels), UiColors.Ink);
            DrawRect(new Rect2(middle - size / 2f, size), Seen(link.RoomA) && Seen(link.RoomB) ? Waiting : UnseenLine.Darkened(0.35f));
        }
        foreach (int room in known)
        {
            var plate = Plate(room);
            bool left = IsLeft(run, floor, room);
            if (Corner)
            {
                bool here = room == run.Room;
                DrawRect(plate, here ? HereLine : Seen(room) ? Waiting : Unseen);
                if (!Seen(room)) DrawRect(plate.Grow(-1f), UnseenLine, false, 2f);
                var marks = CornerIcons(run, floor, room, left);
                DrawPlate(plate, here ? marks.ConvertAll(mark => (mark.Icon, new Color(UiColors.Ink, mark.Color.A))) : marks, [], 1f);
                continue;
            }
            DrawRect(plate, !Seen(room) ? Unseen : left ? Waiting : Done);
            if (!Seen(room)) DrawRect(plate.Grow(-1f), UnseenLine, false, 2f);
            var icons = IconsOf(run, floor, room, left);
            var name = Seen(room) ? Lines(RoomCatalog.All[floor.Rooms[room].RoomId].Name, plate.Size.X - 8f) : [];
            DrawPlate(plate, icons, name, left || room == run.Room ? 1f : Faded + 0.25f);
            if (room == run.Room) DrawRect(plate.Grow(2f), HereLine, false, 3f);
        }
    }

    /// <summary>Where the grid starts, so that all of a floor shows when it fits the box, and the party's room and those round it when not.</summary>
    private Vector2 InView(Rect2 frame, Vector2 here, Vector2 cell)
    {
        var room = Size - Vector2.One * Margin * 2f;
        float Start(float from, float size, float at, float space, float align)
            => (size <= space ? (space - size) * align : Mathf.Clamp(space / 2f - (at - from), space - size, 0f)) - from + Margin;
        return new Vector2(Start(frame.Position.X * cell.X, frame.Size.X * cell.X, here.X * cell.X, room.X, Align.X),
            Start(frame.Position.Y * cell.Y, frame.Size.Y * cell.Y, here.Y * cell.Y, room.Y, Align.Y));
    }

    /// <summary>The one icon of a room on the map in the corner. A plain fight has none.</summary>
    private List<(Texture2D Icon, Color Color)> CornerIcons(DungeonRun run, DungeonFloor floor, int room, bool left)
    {
        var data = floor.Rooms[room];
        bool beaten = run.State(run.Floor, room).Cleared;
        var icon = room == floor.BossRoom && beaten ? StairsIcon : data.Role switch
        {
            DungeonRole.Boss => BossIcon,
            DungeonRole.Entrance => StairsIcon,
            DungeonRole.Treasure => ChestIcon,
            DungeonRole.Secret => SecretIcon,
            _ => room == floor.BossRoom ? StairsIcon : data.Hard ? FightIcon : null,
        };
        return icon == null ? [] : [(icon, left || icon == StairsIcon ? IconColor : new Color(IconColor, Faded))];
    }

    private static Rect2 Cells(DungeonRoom room) => new(room.Cell.x, room.Cell.y, room.Cells.x, room.Cells.y);

    /// <summary>Whether a room still has its fight, its chest or the way out in it.</summary>
    private bool IsLeft(DungeonRun run, DungeonFloor floor, int room)
    {
        var state = run.State(run.Floor, room);
        return floor.Rooms[room].Role switch
        {
            DungeonRole.Treasure => !state.Looted,
            DungeonRole.Secret => !state.Seen || state.Finds?.Any(find => !find.Done) == true,
            DungeonRole.Boss => true,
            _ => floor.Rooms[room].MonsterXp > 0 && !state.Cleared || state.Foes.Count > 0 || floor.Rooms[room].Hard && _harvest(room).Count > 0,
        };
    }

    private List<(Texture2D Icon, Color Color)> IconsOf(DungeonRun run, DungeonFloor floor, int room, bool left)
    {
        var state = run.State(run.Floor, room);
        var data = floor.Rooms[room];
        var faded = new Color(IconColor, Faded);
        var icons = new List<(Texture2D, Color)>();
        switch (data.Role)
        {
            case DungeonRole.Entrance: icons.Add((StairsIcon, IconColor)); break;
            case DungeonRole.Boss: icons.Add(state.Cleared ? (StairsIcon, IconColor) : (BossIcon, IconColor)); break;
            case DungeonRole.Treasure:
                if (data.MonsterXp > 0 && !state.Cleared) icons.Add((FightIcon, IconColor));
                icons.Add((ChestIcon, left ? IconColor : faded));
                if (room == floor.BossRoom && state.Cleared) icons.Add((StairsIcon, IconColor));
                break;
            case DungeonRole.Secret: icons.Add((SecretIcon, left ? IconColor : faded)); break;
            default:
                icons.Add((FightIcon, state.Cleared && state.Foes.Count == 0 ? faded : IconColor));
                if (room == floor.BossRoom) icons.Add((StairsIcon, IconColor));
                break;
        }
        if (data.Hard) icons.AddRange(_harvest(room).Select(item => (Item(item), Colors.White)));
        return icons;
    }

    /// <summary>The icon of a material at the size it was drawn. The files hold it three times as large.</summary>
    private Texture2D Item(string id)
    {
        if (_items.TryGetValue(id, out var small)) return small;
        using var image = HarvestIcons.For(id)!.GetImage();
        if (image.IsCompressed()) image.Decompress();
        image.Resize(IconSquares, IconSquares, Image.Interpolation.Nearest);
        return _items[id] = ImageTexture.CreateFromImage(image);
    }

    /// <summary>The icons in a row with the name under them, in the middle of a room.</summary>
    private void DrawPlate(Rect2 plate, List<(Texture2D Icon, Color Color)> icons, List<string> name, float strength)
    {
        var font = GetThemeDefaultFont();
        int line = NameSize + 2, zoom = IconZoom;
        float Wide(int zoom) => IconSquares * zoom * (icons.Count * 1.25f - 0.25f);
        while (zoom > 1 && (Wide(zoom) > plate.Size.X - 8f || IconSquares * zoom + name.Count * line > plate.Size.Y - 4f)) zoom--;
        int side = IconSquares * zoom, space = side / 4;
        float width = Wide(zoom);
        var at = (plate.GetCenter() - new Vector2(width, side + name.Count * line) / 2f).Round();
        foreach (var (icon, color) in icons)
        {
            DrawTextureRect(icon, new Rect2(at, side, side), false, color);
            at.X += side + space;
        }
        for (int i = 0; i < name.Count; i++)
        {
            float wide = font.GetStringSize(name[i], HorizontalAlignment.Left, -1, NameSize).X;
            DrawString(font, new Vector2(plate.GetCenter().X - wide / 2f, at.Y + side + line * (i + 1) - 3f).Round(), name[i], HorizontalAlignment.Left, -1, NameSize, new Color(Words, strength));
        }
    }

    private List<string> Lines(string name, float width)
    {
        var font = GetThemeDefaultFont();
        var lines = new List<string>();
        foreach (string word in name.Split(' '))
        {
            if (lines.Count > 0 && font.GetStringSize($"{lines[^1]} {word}", HorizontalAlignment.Left, -1, NameSize).X <= width) lines[^1] += $" {word}";
            else lines.Add(word);
        }
        return lines;
    }
}
