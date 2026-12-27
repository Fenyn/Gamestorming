using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story;

/// <summary>A still of the screen that stands over a change of scene and then melts away.</summary>
public partial class FadeOverlay
{
    private TextureRect _still = null!;
    private Tween? _stillTween;

    public bool StillShows => _still.Visible;

    /// <summary>Hold the picture on the screen now over whatever comes next, until <see cref="DropStill"/>.</summary>
    public async Task HoldStill()
    {
        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
        using var picture = Ungilded.Dev.ScreenPicture.Take(GetViewport());
        _stillTween?.Kill();
        _still.Texture = ImageTexture.CreateFromImage(picture);
        _still.Modulate = Colors.White;
        _still.Visible = true;
    }

    /// <summary>Melt the held picture away over <paramref name="seconds"/>.</summary>
    public void DropStill(float seconds)
    {
        if (!StillShows) return;
        _stillTween?.Kill();
        _stillTween = CreateTween().SetIgnoreTimeScale();
        _stillTween.TweenProperty(_still, "modulate:a", 0f, seconds);
        _stillTween.TweenCallback(Callable.From(() =>
        {
            _still.Visible = false;
            _still.Texture = null;
        }));
    }
}
