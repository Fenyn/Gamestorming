using Godot;

namespace Ungilded.Story;

/// <summary>
/// A built 3D place behind the title. It loads on another thread, draws a few frames under a dark cover, and then the cover fades.
/// The place draws in a world of its own at the window's pixels and the player's render scale, and leaves with the title.
/// </summary>
public partial class TitleBackdrop : Control
{
    /// <summary>The place, with a current camera of its own.</summary>
    [Export(PropertyHint.File, "*.tscn")] public string PlaceScene { get; set; } = "";

    /// <summary>Frames the place draws under the cover, so its shaders are ready.</summary>
    [Export] public int WarmFrames { get; set; } = 6;

    [Export] public float FadeSeconds { get; set; } = 0.5f;

    /// <summary>How much of the cover lies over the place behind a page of text, 0 to 1.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float DimShare { get; set; } = 0.8f;

    private enum Stage { Off, Loading, Warming, Shown }

    private SubViewport _view = null!;
    private Control _cover = null!;
    private Tween? _fade;
    private Stage _stage;
    private bool _dim;
    private int _drawn;

    /// <summary>Whether the cover has begun to lift.</summary>
    public bool IsShown => _stage == Stage.Shown;

    public void Open()
    {
        _view = GetNode<SubViewport>("%BackdropView");
        _cover = GetNode<Control>("%BackdropCover");
        Visible = true;
        var asked = ResourceLoader.LoadThreadedRequest(PlaceScene);
        if (asked != Error.Ok) GD.PushError($"[Title] {PlaceScene} did not load: {asked}.");
        else _stage = Stage.Loading;
    }

    /// <summary>Darken the place behind a page of text, or bring it back.</summary>
    public void Dim(bool dim)
    {
        if (_dim == dim) return;
        _dim = dim;
        if (IsShown) FadeCover();
    }

    public override void _Process(double delta)
    {
        if (_stage == Stage.Loading) TakePlace();
        if (_stage is Stage.Off or Stage.Loading) return;
        MatchWindow();
        if (_stage != Stage.Warming || ++_drawn <= WarmFrames) return;
        _stage = Stage.Shown;
        FadeCover();
    }

    private void TakePlace()
    {
        var status = ResourceLoader.LoadThreadedGetStatus(PlaceScene);
        if (status == ResourceLoader.ThreadLoadStatus.InProgress) return;
        _stage = Stage.Off;
        if (status != ResourceLoader.ThreadLoadStatus.Loaded)
        {
            GD.PushError($"[Title] {PlaceScene} did not load: {status}.");
            return;
        }
        MatchWindow();
        _view.AddChild(((PackedScene)ResourceLoader.LoadThreadedGet(PlaceScene)).Instantiate());
        _view.RenderTargetUpdateMode = SubViewport.UpdateMode.WhenVisible;
        _stage = Stage.Warming;
    }

    private void MatchWindow()
    {
        var window = GetWindow();
        if (_view.Size != window.Size) _view.Size = window.Size;
        _view.Scaling3DScale = window.Scaling3DScale;
    }

    private void FadeCover()
    {
        _fade?.Kill();
        _fade = CreateTween();
        _fade.TweenProperty(_cover, "modulate:a", _dim ? DimShare : 0f, FadeSeconds);
    }
}
