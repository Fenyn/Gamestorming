using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story;

/// <summary>
/// A built 3D view shown as a picture. The view scene has a camera and an AnimationPlayer named Anim whose
/// <see cref="ArriveAnimation"/> moves it to its last framing, where it holds. The view draws in its own world, and the
/// game's 3D stops drawing while it is up. A cover hides the first frames until the view has loaded.
/// </summary>
public partial class VistaScenery : CrawlScenery
{
    /// <summary>The view scene, loaded only when the picture opens.</summary>
    [Export(PropertyHint.File, "*.scn,*.tscn")] public string ViewScene { get; set; } = "";

    [Export] public StringName ArriveAnimation { get; set; } = "arrive";

    /// <summary>Frames the view draws under the cover, so its shaders are ready.</summary>
    [Export] public int WarmFrames { get; set; } = 4;

    [Export] public float CoverSeconds { get; set; } = 0.6f;

    /// <summary>The most seconds the camera still takes once <see cref="Hurry"/> is called.</summary>
    [Export] public float HurrySeconds { get; set; } = 4f;

    /// <summary>Seconds in which it comes up to that speed.</summary>
    [Export] public float HurryEaseSeconds { get; set; } = 1.2f;

    private readonly TaskCompletionSource _arrived = new();
    private Viewport _game = null!;
    private Control _cover = null!;
    private SubViewport _view = null!;
    private Node _set = null!;
    private AnimationPlayer? _anim;

    /// <summary>Start loading the view on another thread, so that opening it does not stall.</summary>
    public override void Prepare() => ResourceLoader.LoadThreadedRequest(ViewScene);

    private PackedScene TakeView() =>
        ResourceLoader.LoadThreadedGetStatus(ViewScene) is ResourceLoader.ThreadLoadStatus.InProgress or ResourceLoader.ThreadLoadStatus.Loaded
            ? (PackedScene)ResourceLoader.LoadThreadedGet(ViewScene)
            : ResourceLoader.Load<PackedScene>(ViewScene);

    public override void _Ready()
    {
        base._Ready();
        _cover = GetNode<Control>("%Cover");
        _game = GetViewport();
        _game.Disable3D = true;
        _view = GetNode<SubViewport>("%View");
        _set = TakeView().Instantiate();
        _view.AddChild(_set);
        _anim = _set.GetNodeOrNull<AnimationPlayer>("Anim");
        if (_anim == null) return;
        _anim.Play(ArriveAnimation);
        _anim.Advance(0);
        _anim.Pause();
        _anim.AnimationFinished += _ => _arrived.TrySetResult();
    }

    public override async void Play()
    {
        for (int i = 0; i < WarmFrames && IsInsideTree(); i++)
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (!IsInsideTree()) return;
        CreateTween().SetIgnoreTimeScale().TweenProperty(_cover, "modulate:a", 0f, CoverSeconds);
        if (!_arrived.Task.IsCompleted) _anim?.Play();
    }

    public override Task Arrive() => _anim == null ? Task.CompletedTask : _arrived.Task;

    /// <summary>Speed the camera up gently, so that it rests within <see cref="HurrySeconds"/>.</summary>
    public override void Hurry()
    {
        if (_anim == null || _arrived.Task.IsCompleted) return;
        float left = (float)(_anim.CurrentAnimationLength - _anim.CurrentAnimationPosition);
        if (left <= HurrySeconds) return;
        float pace = (left - HurryEaseSeconds * 0.5f) / (HurrySeconds - HurryEaseSeconds * 0.5f);
        CreateTween().SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut)
            .TweenProperty(_anim, "speed_scale", pace, HurryEaseSeconds);
    }

    /// <summary>The view names the sprites of those who stand in it after the speakers.</summary>
    public override Vector2? SpanOf(string speaker)
    {
        if (_view.GetCamera3D() is not { } camera || _set.GetNodeOrNull<Sprite3D>(speaker) is not { } body) return null;
        var half = camera.GlobalBasis.X * body.Texture.GetWidth() * body.PixelSize * 0.5f;
        return new Vector2(camera.UnprojectPosition(body.GlobalPosition - half).X, camera.UnprojectPosition(body.GlobalPosition + half).X) / _view.Size.X;
    }

    public override void _ExitTree()
    {
        _game.Disable3D = false;
        _arrived.TrySetResult();
    }
}
