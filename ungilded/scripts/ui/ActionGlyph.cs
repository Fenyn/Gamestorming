using System;
using Godot;

namespace Ungilded.UI;

public enum ActionGlyphShape { Diamond, Reaction }

public enum ActionGlyphState { Ready, Spent, Preview, Extra, ExtraPreview, Lost, Disabled }

/// <summary>An action (a diamond) or a reaction (a turning arrow), drawn in flat square cells so it
/// matches the pixel font.</summary>
public partial class ActionGlyph : Control
{
    private static readonly string[] Arrow =
    [
        "....XXXXX....", "...XXXXXXX...", "..XXX...XXX..", ".XXX.....XXX.", ".XX.......XX.", ".XX.......XX.", "..........XX.",
        "...X.....XXX.", "..XX....XXX..", ".XXXXXXXXX...", "XXXXXXXXX....", ".XXX.........", "..XX.........",
    ];

    private ActionGlyphShape _shape;
    private ActionGlyphState _state;
    private int _cell = 1;

    [Export] public ActionGlyphShape Shape { get => _shape; set { _shape = value; QueueRedraw(); } }
    [Export] public ActionGlyphState State { get => _state; set { _state = value; QueueRedraw(); } }

    /// <summary>Screen pixels per drawn cell.</summary>
    [Export] public int Cell { get => _cell; set { _cell = Math.Max(1, value); QueueRedraw(); } }

    /// <summary>Outline width of a hollow diamond, in cells.</summary>
    private int OutlineCells => _state is ActionGlyphState.Preview or ActionGlyphState.ExtraPreview && _cell > 1 ? 2 : 1;

    private Color Colour => _state switch
    {
        ActionGlyphState.Ready or ActionGlyphState.Preview => UiColors.Accent,
        ActionGlyphState.Extra or ActionGlyphState.ExtraPreview => UiColors.HpHigh,
        ActionGlyphState.Lost => UiColors.Enemy,
        _ => UiColors.Line,
    };

    public override void _Draw()
    {
        if (_shape == ActionGlyphShape.Reaction) DrawArrow();
        else DrawDiamond();
    }

    private void DrawArrow()
    {
        var origin = Origin(Arrow.Length);
        for (int y = 0; y < Arrow.Length; y++)
            for (int x = 0; x < Arrow[y].Length; x++)
                if (Arrow[y][x] == 'X') Fill(origin, x, y, 1);
    }

    private void DrawDiamond()
    {
        int cells = (int)(Math.Min(Size.X, Size.Y) / _cell);
        if (cells % 2 == 0) cells--;
        if (cells < 1) return;
        int centre = cells / 2;
        var origin = Origin(cells);
        bool filled = _state is ActionGlyphState.Ready or ActionGlyphState.Extra or ActionGlyphState.Disabled;
        for (int y = 0; y < cells; y++)
        {
            int half = centre - Math.Abs(y - centre);
            int hole = filled ? -1 : half - OutlineCells;
            if (hole < 0)
            {
                Fill(origin, centre - half, y, half * 2 + 1);
                continue;
            }
            Fill(origin, centre - half, y, half - hole);
            Fill(origin, centre + hole + 1, y, half - hole);
        }
        if (_state != ActionGlyphState.Lost) return;
        for (int i = -(centre / 2 - 1); i <= centre / 2 - 1; i++)
        {
            Fill(origin, centre + i, centre + i, 1);
            if (i != 0) Fill(origin, centre + i, centre - i, 1);
        }
    }

    private Vector2 Origin(int cells) => ((Size - Vector2.One * cells * _cell) / 2).Floor();

    private void Fill(Vector2 origin, int x, int y, int width)
        => DrawRect(new Rect2(origin + new Vector2(x, y) * _cell, new Vector2(width, 1) * _cell), Colour);
}
