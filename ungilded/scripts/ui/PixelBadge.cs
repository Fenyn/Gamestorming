using Godot;

namespace Ungilded.UI;

/// <summary>A condition badge in a row. Its side snaps to a whole multiple of the art's 16 pixels on the screen, so every
/// art pixel stays the same size when the interface is scaled (32 px at 1080p, 48 at 1440p).</summary>
public partial class PixelBadge : TextureRect
{
    /// <summary>The side of a badge in its own pixels.</summary>
    public const int Art = 16;

    /// <summary>The side to aim for, in interface pixels.</summary>
    public int Side
    {
        get => _side;
        set
        {
            _side = value;
            if (IsInsideTree()) Fit();
        }
    }

    private int _side = 2 * Art;

    public PixelBadge()
    {
        ExpandMode = ExpandModeEnum.IgnoreSize;
        StretchMode = StretchModeEnum.KeepAspectCentered;
        TextureFilter = TextureFilterEnum.Nearest;
        SizeFlagsVertical = SizeFlags.ShrinkCenter;
        MouseFilter = MouseFilterEnum.Ignore;
    }

    public override void _EnterTree()
    {
        GetTree().Root.SizeChanged += Fit;
        Fit();
    }

    public override void _ExitTree() => GetTree().Root.SizeChanged -= Fit;

    private void Fit() => CustomMinimumSize = Vector2.One * Snap(this, Side);

    /// <summary>The whole multiple of <see cref="Art"/> screen pixels nearest to <paramref name="side"/>, in interface pixels.</summary>
    public static float Snap(Node on, float side)
    {
        float scale = on.GetViewport()?.GetFinalTransform().Scale.X ?? 1;
        return scale <= 0 ? side : Mathf.Max(1, Mathf.Round(side * scale / Art)) * Art / scale;
    }
}
