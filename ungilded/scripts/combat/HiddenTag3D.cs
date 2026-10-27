using Godot;

namespace Ungilded.Combat;

/// <summary>
/// The tag ("3A") over a hidden foe's marked square, where its body and HP plate are not drawn. A
/// fixed-size billboard, scaled each frame so one font pixel covers one HUD pixel as the name plates are.
/// Brighter while the pointer is on the square.
/// </summary>
public partial class HiddenTag3D : Label3D
{
    [Export] public Color RestColor { get; set; } = new(0.84f, 0.3f, 0.28f, 0.85f);
    [Export] public Color HoverColor { get; set; } = new(1f, 0.93f, 0.86f, 1f);

    public override void _Ready()
    {
        Visible = false;
        SetProcess(false);
    }

    public void ShowTag(string tag, bool hovered)
    {
        Text = tag;
        Modulate = hovered ? HoverColor : RestColor;
        Visible = tag.Length > 0;
        SetProcess(Visible);
        if (Visible) FitToScreen();
    }

    public void HideTag()
    {
        Visible = false;
        SetProcess(false);
    }

    public override void _Process(double delta) => FitToScreen();

    private void FitToScreen()
    {
        var camera = GetViewport()?.GetCamera3D();
        float height = GetViewport()?.GetVisibleRect().Size.Y ?? 0;
        if (camera == null || height <= 0) return;
        PixelSize = 2f * Mathf.Tan(Mathf.DegToRad(camera.Fov) / 2f) / height;
    }
}
