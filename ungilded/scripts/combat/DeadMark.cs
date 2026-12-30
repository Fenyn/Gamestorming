using Godot;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>The skull over a dead hero's body. It keeps one size on the screen at any zoom.</summary>
public partial class DeadMark : Sprite3D
{
    [Export] public float Side { get; set; } = 48f;
    [Export] public float FadeSeconds { get; set; } = 0.4f;

    private Tween? _fade;

    public override void _Ready() => Hide();

    public void ShowMark(bool atOnce)
    {
        _fade?.Kill();
        Show();
        Modulate = Colors.White;
        if (atOnce) return;
        Modulate = Colors.White with { A = 0f };
        _fade = CreateTween();
        _fade.TweenProperty(this, "modulate:a", 1f, FadeSeconds);
    }

    public override void _Process(double delta)
    {
        if (!Visible || GetViewport()?.GetCamera3D() is not { } camera || Texture is not { } badge) return;
        float screen = GetViewport().GetVisibleRect().Size.Y;
        if (screen <= 0) return;
        float pixel = 2f * Mathf.Tan(Mathf.DegToRad(camera.Fov) / 2f) / screen;
        PixelSize = pixel * PixelBadge.Snap(this, Side) / badge.GetWidth();
    }
}
