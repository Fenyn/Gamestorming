using System;
using System.Collections.Generic;

namespace Ungilded.Data;

/// <summary>One picture of the player's own hero: which body cell it shows, from which side, whether the eyes are shut, and how many rows of the cell it has.</summary>
public readonly record struct OwnHeroPicture(int Cell, int View, bool Shut, int Rows);

/// <summary>Pixels packed in cells of one size, side by side in rows. Each is a slot number, 0 is clear.</summary>
public sealed record SlotSheet(byte[] Pixels, int Width, int CellWidth, int CellHeight)
{
    public int At(int cell, int x, int y)
    {
        int columns = Width / CellWidth;
        return Pixels[(cell / columns * CellHeight + y) * Width + cell % columns * CellWidth + x];
    }
}

/// <summary>Joins a body, a head and the colors into one picture, and works out its lighting picture. The rules are those of
/// design/player-creator/parts/join5.py and tools/art/sprite_normals.py.</summary>
public sealed class OwnHeroPainter(int width, int hangs, int sideView)
{
    /// <summary>In the map of head columns and rows: no head here.</summary>
    private const int NoHead = 255;
    private const int HairFrom = 5, HairTo = 8;
    /// <summary>The most pixels of a hole that closes.</summary>
    private const int HoleSize = 3;

    /// <param name="head">The cell of <paramref name="heads"/>.</param>
    /// <param name="colors">Red, green and blue for each slot.</param>
    public (byte[] Color, byte[] Normal) Paint(OwnHeroPicture picture, SlotSheet body, SlotSheet headAt, SlotSheet heads, int head, bool hat, byte[] colors)
    {
        return Finish(Join(picture, body, headAt, heads, head, hat), picture.Rows, colors);
    }

    /// <param name="layers">The picture without its head from back to front, each a sheet and a cell.</param>
    /// <param name="headAfter">How many of the layers are behind the head.</param>
    /// <param name="at">The cells for the place of the head: column, column under headwear, row.</param>
    public (byte[] Color, byte[] Normal) Paint(OwnHeroPicture picture, IReadOnlyList<(SlotSheet Sheet, int Cell)> layers, int headAfter, SlotSheet headAt, int[] at,
        SlotSheet heads, int head, bool hat, byte[] colors)
    {
        var slots = new byte[width * picture.Rows];
        for (int y = 0; y < picture.Rows; y++)
            for (int x = 0; x < width; x++)
            {
                int column = headAt.At(at[hat ? 1 : 0], x, y), row = headAt.At(at[2], x, y), slot = 0;
                int skull = column == NoHead || row == NoHead ? 0 : heads.At(head, column, row);
                bool front = picture.View == sideView && row >= hangs && skull is >= HairFrom and <= HairTo;
                for (int n = layers.Count - 1; n >= 0 && slot == 0; n--)
                {
                    if (n == headAfter - 1 && skull > 0 || front) slot = skull;
                    else slot = layers[n].Sheet.At(layers[n].Cell, x, y);
                }
                slots[y * width + x] = (byte)slot;
            }
        return Finish(slots, picture.Rows, colors);
    }

    private (byte[] Color, byte[] Normal) Finish(byte[] slots, int rows, byte[] colors)
    {
        Close(slots);
        var color = new byte[slots.Length * 4];
        for (int n = 0; n < slots.Length; n++)
        {
            if (slots[n] == 0) continue;
            Array.Copy(colors, slots[n] * 3, color, n * 4, 3);
            color[n * 4 + 3] = 255;
        }
        return (color, SpriteNormals.Page(color, width, rows));
    }

    private byte[] Join(OwnHeroPicture picture, SlotSheet body, SlotSheet headAt, SlotSheet heads, int head, bool hat)
    {
        var slots = new byte[width * picture.Rows];
        for (int y = 0; y < picture.Rows; y++)
            for (int x = 0; x < width; x++)
            {
                int column = headAt.At(picture.Cell * 3 + (hat ? 1 : 0), x, y), row = headAt.At(picture.Cell * 3 + 2, x, y);
                int skull = column == NoHead || row == NoHead ? 0 : heads.At(head, column, row);
                int over = body.At(picture.Cell * 2 + 1, x, y);
                // From the side, long hair hangs in front of the near arm.
                bool front = picture.View == sideView && row >= hangs && skull is >= HairFrom and <= HairTo;
                slots[y * width + x] = (byte)(over > 0 && !front ? over : skull > 0 ? skull : body.At(picture.Cell * 2, x, y));
            }
        return slots;
    }

    /// <summary>Holes of a few pixels take the color most of their neighbors have.</summary>
    private void Close(byte[] slots)
    {
        int height = slots.Length / width;
        var hole = new List<int>();
        var edge = new int[256];
        for (int start = 0; start < slots.Length; start++)
        {
            if (slots[start] != 0) continue;
            hole.Clear();
            hole.Add(start);
            Array.Clear(edge);
            bool open = false;
            for (int n = 0; n < hole.Count && !open; n++)
            {
                int x = hole[n] % width, y = hole[n] / width;
                open = x == 0 || y == 0 || x == width - 1 || y == height - 1;
                if (open) break;
                foreach (int next in (ReadOnlySpan<int>)[hole[n] + width, hole[n] - width, hole[n] + 1, hole[n] - 1])
                    if (slots[next] != 0) edge[slots[next]]++;
                    else if (!hole.Contains(next)) hole.Add(next);
                open = hole.Count > HoleSize;
            }
            if (open) continue;
            int most = 0;
            for (int slot = 1; slot < edge.Length; slot++) if (edge[slot] > edge[most]) most = slot;
            foreach (int n in hole) slots[n] = (byte)most;
        }
    }
}
