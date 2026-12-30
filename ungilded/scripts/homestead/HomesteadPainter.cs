using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Homestead;

/// <summary>Draws a <see cref="HomesteadSheet"/> as the hand that drew the lower ward does (tools/art/lower_ward/map/draw_ward_map.py): unsteady
/// edges, a locked palette, and woods, water and roads that fade out past what the party has seen.</summary>
public sealed class HomesteadPainter
{
    /// <summary>Pixels to a tile.</summary>
    public const int Tile = 4;

    /// <summary>How many tiles the woods go on past a map, and how many a road or a stream does.</summary>
    private const float WoodsReach = 8f, RoadReach = 13f;
    private const int CrownStep = 6;

    private static readonly int[] Bayer = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };
    private static readonly string[][] Crowns =
    {
        new[] { "..kkkk..", ".kLLLFkk", "kLLFFFFk", "kLFFLFFk", "kFFFFFFk", ".kFFkFk.", "..kkkk.." },
        new[] { "...k...", "..kLk..", "..kLk..", ".kLFFk.", ".kLFFk.", "kLFFFFk", "kFFFFFk", ".kkbkk." },
        new[] { ".kkkk.", "kLLFFk", "kLFFFk", "kFFFFk", ".kkkk." },
    };

    private readonly HomesteadSheet _sheet;
    private readonly MapMarks _marks;
    private readonly Dictionary<char, Color> _colors;
    private readonly int _wide, _high;
    private readonly SheetTile[] _kinds;
    private readonly byte[] _pixels;

    public HomesteadPainter(HomesteadSheet sheet, MapMarks marks)
    {
        (_sheet, _marks, _colors) = (sheet, marks, marks.Colors());
        (_wide, _high) = (sheet.Area.Size.X * Tile, sheet.Area.Size.Y * Tile);
        (_kinds, _pixels) = (new SheetTile[_wide * _high], new byte[_wide * _high * 4]);
    }

    public Image Paint()
    {
        for (int y = 0; y < _high; y++)
            for (int x = 0; x < _wide; x++) _kinds[y * _wide + x] = KindAt(x, y);
        for (int y = 0; y < _high; y++)
            for (int x = 0; x < _wide; x++) Ground(x, y);
        Woods();
        foreach (var mark in _sheet.Marks.OrderBy(mark => mark.At.Y))
        {
            if (mark.Plot.HasArea()) Plot(mark.Plot);
            if (mark.Mark.Length > 0) Stamp(_marks.Marks[mark.Mark], Pixels(mark.At));
        }
        return Image.CreateFromData(_wide, _high, false, Image.Format.Rgba8, _pixels);
    }

    private Vector2I Pixels(Vector2 tile) => (Vector2I)((tile - _sheet.Area.Position) * Tile).Round();

    /// <summary>The ground under a pixel. The hand sways a little, and past the maps the roads and the water run on until they fade.</summary>
    private SheetTile KindAt(int x, int y)
    {
        var at = new Vector2(x + (Noise(x, y, 9, 1) - 0.5f) * 5f, y + (Noise(x, y, 9, 2) - 0.5f) * 5f) / Tile + _sheet.Area.Position;
        var (tile, far) = Nearest(at);
        if (far < 0f) return SheetTile.None;
        var kind = _sheet.At(tile.X, tile.Y);
        float dither = (Bayer[(y & 3) * 4 + (x & 3)] + 0.5f) / 16f;
        if (kind == SheetTile.Rock && _sheet.StoneDepth(tile.X, tile.Y) > 2f + Noise(x, y, 24, 17) * 7f) kind = SheetTile.Trees;
        if (far == 0f) return kind == SheetTile.Water && _sheet.StreamEnd(tile.X, tile.Y) < dither ? SheetTile.Trees : kind;
        if (kind is SheetTile.Road or SheetTile.Water or SheetTile.Bridge)
        {
            // It swings more the farther it goes from what they know.
            var swung = Nearest(at + Vector2.One * (Noise(x, y, 40, 3) - 0.5f) * far * 0.8f).Tile;
            if (_sheet.At(swung.X, swung.Y) is SheetTile.Road or SheetTile.Water && 1f - far / RoadReach > dither) return kind == SheetTile.Bridge ? SheetTile.Road : kind;
        }
        if (kind is SheetTile.Grass or SheetTile.Paving or SheetTile.Bank && far < Noise(x, y, 26, 4) * 9f - 2f) return SheetTile.Grass;
        return 1f - (far - Noise(x, y, 30, 5) * 5f) / WoodsReach + 0.1f > dither ? kind == SheetTile.Rock ? SheetTile.Rock : SheetTile.Trees : SheetTile.None;
    }

    /// <summary>The nearest tile of a map the party has seen, and how far away it is. Below 0 when nothing is near.</summary>
    private (Vector2I Tile, float Far) Nearest(Vector2 at)
    {
        var tile = new Vector2I(Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Y));
        (Vector2I Tile, float Far) best = (tile, -1f);
        foreach (var map in _sheet.Maps)
        {
            if (map.HasPoint(tile)) return (tile, 0f);
            var close = tile.Clamp(map.Position, map.End - Vector2I.One);
            float far = at.DistanceTo(close + Vector2.One * 0.5f);
            if (far < RoadReach + 8f && (best.Far < 0f || far < best.Far)) best = (close, far);
        }
        return best;
    }

    private SheetTile Kind(int x, int y) => x < 0 || y < 0 || x >= _wide || y >= _high ? SheetTile.None : _kinds[y * _wide + x];

    private void Ground(int x, int y)
    {
        var kind = Kind(x, y);
        if (kind == SheetTile.None) return;
        bool Beside(Func<SheetTile, bool> what) => what(Kind(x - 1, y)) || what(Kind(x + 1, y)) || what(Kind(x, y - 1)) || what(Kind(x, y + 1));
        float dither = (Bayer[(y & 3) * 4 + (x & 3)] + 0.5f) / 16f, hash = Hash(x, y, 6);
        bool tick = Hash(x / 5, y / 3, 7) < 0.07f && y % 3 == 1 && x % 5 < 3;
        Put(x, y, kind switch
        {
            SheetTile.Grass => Beside(IsShut) && hash < 0.8f ? 'k' : tick ? 'w' : Noise(x, y, 34, 8) > dither * 0.5f + 0.42f ? 't' : 's',
            SheetTile.Road => Noise(x, y, 12, 9) * 0.6f + 0.35f > dither ? 'S' : 'w',
            SheetTile.Paving => x % 4 == 0 || y % 4 == 0 ? 's' : 'w',
            SheetTile.Water => Beside(near => near is not (SheetTile.Water or SheetTile.None or SheetTile.Bridge)) && hash < 0.92f ? 'S' : tick ? 'A' : 'D',
            SheetTile.Bank => dither < 0.35f ? 'w' : 't',
            SheetTile.Bridge => x % 3 == 0 ? 'b' : 'f',
            SheetTile.Soil => y % 3 == 0 ? 'o' : 'b',
            SheetTile.Fence => (x & 3) is 1 or 2 && (y & 3) is 1 or 2 ? 'f' : (y & 3) == 2 || (x & 3) == 1 ? 'b' : 't',
            SheetTile.Rock => Beside(IsOpen) && hash < 0.9f ? 'S' : tick ? 'w' : (x + y * 2 + (int)(Noise(x, y, 11, 10) * 22f)) % 13 == 0 ? 's' : 'd',
            _ => 'n',
        });
    }

    private static bool IsShut(SheetTile kind) => kind is SheetTile.Trees or SheetTile.Rock;
    private static bool IsOpen(SheetTile kind) => kind is SheetTile.Grass or SheetTile.Road or SheetTile.Paving;

    /// <summary>A crown for every few steps of wood, thinner where the wood fades, and one for each lone tree of the farm.</summary>
    private void Woods()
    {
        var crowns = new List<Vector2I>();
        for (int y = 0; y < _high; y += CrownStep - 1)
            for (int x = 0; x < _wide; x += CrownStep)
            {
                var at = new Vector2I(x + (int)(Hash(x, y, 11) * 5f), y + (int)(Hash(x, y, 12) * 4f));
                if (Kind(at.X, at.Y) == SheetTile.Trees && Hash(x, y, 13) < 0.86f) crowns.Add(at);
            }
        crowns.AddRange(_sheet.Trees.Select(tree => Pixels(new Vector2(tree.X + 0.5f, tree.Y + 0.5f))));
        foreach (var at in crowns.OrderBy(at => at.Y))
        {
            bool near = false;
            for (int step = 3; step <= 9 && !near; step += 3) near = IsOpen(Kind(at.X - step, at.Y)) || IsOpen(Kind(at.X + step, at.Y)) || IsOpen(Kind(at.X, at.Y - step)) || IsOpen(Kind(at.X, at.Y + step));
            Stamp(Crowns[(int)(Hash(at.X, at.Y, 18) * Crowns.Length)], at, letter => letter switch { 'L' => near ? 'w' : 't', 'F' => near ? 's' : 'd', _ => letter });
        }
    }

    /// <summary>The ground of a building: brown earth inside an unsteady line.</summary>
    private void Plot(Rect2 plot)
    {
        var from = Pixels(plot.Position);
        var to = Pixels(plot.End);
        for (int y = from.Y - 2; y <= to.Y + 2; y++)
            for (int x = from.X - 2; x <= to.X + 2; x++)
            {
                float swayX = (Noise(x, y, 8, 14) - 0.5f) * 3f, swayY = (Noise(x, y, 8, 15) - 0.5f) * 3f;
                float inside = Math.Min(Math.Min(x + swayX - from.X, to.X - x - swayX), Math.Min(y + swayY - from.Y, to.Y - y - swayY));
                if (inside < 0f) continue;
                Put(x, y, inside < 1f ? 'k' : inside < 2f && Hash(x, y, 16) < 0.95f ? 'f' : 'b');
            }
    }

    private void Stamp(string[] rows, Vector2I middle, Func<char, char>? recolor = null)
    {
        var corner = middle - new Vector2I(rows[0].Length / 2, rows.Length / 2);
        for (int y = 0; y < rows.Length; y++)
            for (int x = 0; x < rows[y].Length; x++)
                if (rows[y][x] != '.') Put(corner.X + x, corner.Y + y, recolor?.Invoke(rows[y][x]) ?? rows[y][x]);
    }

    private void Put(int x, int y, char letter)
    {
        if (x < 0 || y < 0 || x >= _wide || y >= _high) return;
        int at = (y * _wide + x) * 4;
        var color = _colors[letter];
        (_pixels[at], _pixels[at + 1], _pixels[at + 2], _pixels[at + 3]) = ((byte)color.R8, (byte)color.G8, (byte)color.B8, 255);
    }

    private static float Hash(int x, int y, int seed)
    {
        uint hash = (uint)(x * 374761393 + y * 668265263 + seed * 1442695041);
        hash = (hash ^ (hash >> 13)) * 1274126177;
        return ((hash ^ (hash >> 16)) & 0xffffff) / 16777216f;
    }

    /// <summary>Smooth noise from 0 to 1 with bumps <paramref name="size"/> pixels wide.</summary>
    private static float Noise(int x, int y, int size, int seed)
    {
        int left = x / size, top = y / size;
        float across = Mathf.SmoothStep(0f, 1f, x % size / (float)size), down = Mathf.SmoothStep(0f, 1f, y % size / (float)size);
        return Mathf.Lerp(Mathf.Lerp(Hash(left, top, seed), Hash(left + 1, top, seed), across), Mathf.Lerp(Hash(left, top + 1, seed), Hash(left + 1, top + 1, seed), across), down);
    }
}
