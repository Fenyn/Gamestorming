using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>
/// A thin outcome strip: four segments whose widths are the chances of the roller's crit failure, failure,
/// success and crit success, left to right as on the dice panel's degree track, in its roll tones. A masked
/// roll draws a hatch.
/// </summary>
public partial class OddsStrip : Control
{
    /// <summary>Gap in pixels between two non-empty segments.</summary>
    [Export] public int Gap { get; set; } = 1;

    /// <summary>Distance in pixels between hatch lines on a masked strip.</summary>
    [Export] public int HatchStride { get; set; } = 6;

    [Export] public float HatchAlpha { get; set; } = 0.55f;

    [Export] public float HatchWidth { get; set; } = 2f;

    private Bands? _bands;

    public Bands? Bands => _bands;

    public void SetBands(Bands? bands)
    {
        _bands = bands;
        QueueRedraw();
    }

    /// <summary>Left and right x of zone <paramref name="zone"/>, equal when it is empty.</summary>
    public (float Left, float Right) Segment(int zone)
    {
        if (_bands == null) return (0, 0);
        var widths = Widths();
        float x = 0;
        for (int i = 0; i < zone; i++) x += widths[i];
        return (x, x + widths[zone]);
    }

    /// <summary>Whole-pixel widths; the rounding remainder goes to the widest segment so the strip stays full.</summary>
    private float[] Widths()
    {
        var widths = new float[4];
        int widest = 0;
        float sum = 0;
        float total = Mathf.Max(_bands!.Total, 0.0001f);
        // Before the first layout the strip has no size yet; its minimum width is the width it lays out at.
        float span = Size.X > 0 ? Size.X : CustomMinimumSize.X;
        for (int i = 0; i < 4; i++)
        {
            widths[i] = Mathf.Round(span * _bands[i] / total);
            sum += widths[i];
            if (_bands[i] > _bands[widest]) widest = i;
        }
        widths[widest] += span - sum;
        return widths;
    }

    public override void _Draw()
    {
        DrawRect(new Rect2(Vector2.Zero, Size), UiColors.Ink);
        if (_bands == null)
        {
            DrawHatch();
            return;
        }
        var widths = Widths();
        float x = 0;
        for (int zone = 0; zone < 4; zone++)
        {
            float width = widths[zone];
            if (width <= 0) continue;
            float gap = x > 0 ? Gap : 0;
            DrawRect(new Rect2(x + gap, 0, width - gap, Size.Y), RollTone.For(zone, _bands.EnemyRoll));
            x += width;
        }
    }

    private void DrawHatch()
    {
        var color = UiColors.TextDim;
        color.A = HatchAlpha;
        float h = Size.Y;
        for (float x = -h; x < Size.X; x += HatchStride)
        {
            float t0 = Mathf.Max(0, -x / h), t1 = Mathf.Min(1, (Size.X - x) / h);
            if (t1 <= t0) continue;
            DrawLine(new Vector2(x + t0 * h, h - t0 * h), new Vector2(x + t1 * h, h - t1 * h), color, HatchWidth);
        }
    }
}
