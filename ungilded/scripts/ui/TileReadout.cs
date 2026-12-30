using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// The FFT tile readout at the top right: the hovered tile's height in feet as a large number,
/// and its surface under it, followed by what it costs to enter and its light where they are not
/// the usual ("Mud · Difficult terrain · Darkness"). Hidden while no tile is hovered. Renders plain values only.
/// </summary>
public partial class TileReadout : Control
{
    private Label _height = null!;
    private Label _surface = null!;

    private bool _shown, _held;

    /// <summary>Hidden while a moment holds the screen. The tile it stands for comes back after.</summary>
    public bool Held
    {
        get => _held;
        set { _held = value; Visible = _shown && !_held; }
    }

    public string HeightText => _height.Text;
    public string SurfaceText => _surface.Text;

    public override void _Ready()
    {
        _height = GetNode<Label>("%HeightValue");
        _surface = GetNode<Label>("%Surface");
        Visible = false;
    }

    /// <summary>Show a tile, or hide the readout when <paramref name="heightFeet"/> is null.
    /// <paramref name="cost"/> is "Difficult terrain" and the like, or null for plain ground.
    /// <paramref name="light"/> is "Dim light" or "Darkness", or null for bright light.</summary>
    public void Render(int? heightFeet, string surface, string? cost = null, string? light = null)
    {
        _shown = heightFeet != null;
        Visible = _shown && !_held;
        if (heightFeet is not { } feet) return;
        _height.Text = $"{feet} ft";
        _surface.Text = string.Join(" · ", new[] { surface, cost, light }.Where(part => part != null));
    }
}
