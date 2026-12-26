using System;
using Godot;

namespace Ungilded.UI;

/// <summary>The roll panel's own icons, then the condition icons.</summary>
[GlobalClass]
public partial class RollIcons : Resource
{
    public const string MultipleAttack = "multiple attack", Range = "range", Cover = "cover", Shield = "shield";

    /// <summary>The cells of the sheet, left to right (tools/art/draw_roll_icons.py).</summary>
    private static readonly string[] SheetOrder = { MultipleAttack, Range, Cover, Shield };

    [Export] public Texture2D Sheet { get; set; } = null!;
    [Export] public ConditionIconSet Conditions { get; set; } = null!;
    /// <summary>The side of an icon in its own pixels, on the sheet and in the condition icons.</summary>
    [Export] public int Cell { get; set; } = 22;

    public bool Has(string name) => Array.IndexOf(SheetOrder, name) >= 0 || Conditions.Has(name);

    public void Draw(CanvasItem on, string name, Rect2 place, float alpha)
    {
        int cell = Array.IndexOf(SheetOrder, name);
        if (cell >= 0) on.DrawTextureRectRegion(Sheet, place, new Rect2(cell * Cell, 0, Cell, Cell), new Color(1, 1, 1, alpha));
        else if (Conditions.Find(name) is { } icon) on.DrawTextureRect(icon, place, false, new Color(1, 1, 1, alpha));
    }
}
