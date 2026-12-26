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

    private readonly TaskCompletionSource _arrived = new();
    private Viewport _game = null!;
    private Control _cover = null!;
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
        var view = TakeView().Instantiate();
        GetNode<SubViewport>("%View").AddChild(view);
        _anim = view.GetNodeOrNull<AnimationPlayer>("Anim");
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

    public override void SkipToEnd()
    {
        if (_anim == null || _arrived.Task.IsCompleted) return;
        _anim.Play(ArriveAnimation);
        _anim.Seek(_anim.CurrentAnimationLength, true);
        _anim.Pause();
        _arrived.TrySetResult();
    }

    public override void _ExitTree()
    {
        _game.Disable3D = false;
        _arrived.TrySetResult();
    }
}
