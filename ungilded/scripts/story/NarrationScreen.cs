using System;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;

namespace Ungilded.Story;

/// <summary>
/// Full-screen narration between two black bars. The words sit in the lower bar, one paragraph of a
/// line per page, in centred lines of balanced width. Between the bars is the line's
/// <see cref="DialogueLine.Scenery"/>, or black, or, when the line has
/// <see cref="DialogueLine.RevealsSet"/>, what the director built behind the narration (a cutscene
/// set or the field). When the last line reveals the set, the bars slide out as its last page fades.
/// Each page fades in, waits for a click, Enter or Space, and fades out. Advancing during the
/// fade-in shows the page at once. A page the caller holds waits for the caller's task instead, and
/// an advance only tells the caller. A new scenery crossfades over the old one. The task from
/// <see cref="Play"/> completes after the last page and its scenery fade out.
/// </summary>
public partial class NarrationScreen : CanvasLayer
{
    private static readonly StringName FontItem = "font";
    private static readonly StringName FontSizeItem = "font_size";

    [Export] public float FadeSeconds { get; set; } = 0.6f;

    [Export] public float SceneryFadeSeconds { get; set; } = 1.2f;

    /// <summary>Widest line of page text, in screen pixels.</summary>
    [Export] public float WrapWidth { get; set; } = 1200f;

    /// <summary>Height of the crawl art, in art pixels. The space between the bars is a multiple of it.</summary>
    [Export] public float PictureStep { get; set; } = 180f;

    /// <summary>The scenery on screen, or null over black or over what the director built.</summary>
    public CrawlScenery? Scenery => _scenery;

    /// <summary>Fires as the first page of each line starts to fade in.</summary>
    public event Action<DialogueLine>? PageStarted;

    public bool IsShowing { get; private set; }

    /// <summary>True once the current page has fully faded in and waits for input.</summary>
    public bool IsWaiting => _pageDone != null && _fade == null;

    /// <summary>True while the caret that asks for a click shows.</summary>
    public bool ShowsAdvanceMark => _advanceMark.Visible;

    /// <summary>Pixels between the bottom of the current page's text and the caret. Negative when they overlap.</summary>
    public float GapAboveMark => _advanceMark.GlobalPosition.Y - (_page.GlobalPosition.Y + _page.GetMinimumSize().Y);

    /// <summary>The scenery scene behind the current page, or null over black.</summary>
    public PackedScene? CurrentScenery => _sceneryScene;

    /// <summary>True while the black behind the page is down and what the director built shows through.</summary>
    public bool ShowsSet => _background.Modulate.A < 1f;

    private Control _root = null!;
    private Control _background = null!;
    private Tween? _backgroundFade;
    private Control _sceneryHolder = null!;
    private Control _topBar = null!;
    private Control _bottomBar = null!;
    private Control _centre = null!;
    private float _topBarAuthored;
    private float _bottomBarAuthored;
    private float _topBarHeight;
    private float _bottomBarHeight;
    private float _barReveal = 1f;
    private Tween? _barSlide;
    private Control _pad = null!;
    private Label _page = null!;
    private Control _advanceMark = null!;
    private Tween? _fade;
    private TaskCompletionSource? _fadeDone;
    private float _fadeTarget;
    private TaskCompletionSource? _pageDone;
    private PackedScene? _sceneryScene;
    private CrawlScenery? _scenery;

    public override void _Ready()
    {
        _root = GetNode<Control>("%Root");
        _background = GetNode<Control>("%Background");
        _sceneryHolder = GetNode<Control>("%Scenery");
        _topBar = GetNode<Control>("%TopBar");
        _bottomBar = GetNode<Control>("%BottomBar");
        _centre = GetNode<Control>("%Center");
        _topBarAuthored = _topBar.OffsetBottom;
        _bottomBarAuthored = -_bottomBar.OffsetTop;
        FitBars();
        _root.Resized += FitBars;
        _pad = GetNode<Control>("%Pad");
        _page = GetNode<Label>("%Page");
        _advanceMark = GetNode<Control>("%AdvanceMark");
        _root.Visible = false;
        _root.GuiInput += OnRootInput;
    }

    /// <summary>The words' rectangle on screen.</summary>
    public Rect2 PageRect => _page.GetGlobalRect();

    /// <summary>The lower bar's rectangle on screen.</summary>
    public Rect2 BottomBarRect => _bottomBar.GetGlobalRect();

    /// <summary>The space between the bars on screen, where the picture or the set shows.</summary>
    public Rect2 PictureRect
    {
        get
        {
            var top = _topBar.GetGlobalRect();
            return new Rect2(top.Position.X, top.End.Y, top.Size.X, _bottomBar.GetGlobalRect().Position.Y - top.End.Y);
        }
    }

    /// <summary>1 with both bars fully in, 0 with both off the screen.</summary>
    public float BarReveal
    {
        get => _barReveal;
        private set
        {
            _barReveal = value;
            _topBar.OffsetBottom = _topBarHeight * value;
            _bottomBar.OffsetTop = -_bottomBarHeight * value;
        }
    }

    /// <summary>Show every paragraph of every line of <paramref name="sequence"/> as its own page.
    /// <paramref name="hold"/> is called as each line starts, with a task that completes when the
    /// player advances the line's last page. A task it returns holds that page in place of the
    /// advance: the page fades out when the returned task completes.</summary>
    public async Task Play(DialogueSequence sequence, Func<DialogueLine, Task, Task?>? hold = null)
    {
        IsShowing = true;
        _root.Visible = true;
        _barSlide?.Kill();
        BarReveal = 1f;
        ModalStack.Instance?.Push(this);
        try
        {
            foreach (var line in sequence.Lines)
            {
                var paragraphs = DialogueBox.WithoutTags(line.Text).Split(BalancedWrap.ParagraphBreak);
                var lineDone = new TaskCompletionSource();
                Task? held = null;
                for (int i = 0; i < paragraphs.Length; i++)
                {
                    bool last = i == paragraphs.Length - 1;
                    var waiting = last ? lineDone : new TaskCompletionSource();
                    SetPage(paragraphs[i]);
                    _pageDone = waiting;
                    if (i == 0)
                    {
                        ShowBackground(!line.RevealsSet);
                        _ = ShowScenery(line.Scenery);
                        PageStarted?.Invoke(line);
                        held = hold?.Invoke(line, lineDone.Task);
                    }
                    await FadePage(1f);
                    _advanceMark.Visible = true;
                    await (last && held != null ? held : waiting.Task);
                    // The page is done either way, so an advance during its fade-out does not cut it.
                    waiting.TrySetResult();
                    _advanceMark.Visible = false;
                    if (last && line.RevealsSet && line == sequence.Lines[^1]) SlideBarsOut();
                    await FadePage(0f);
                }
            }
            await ShowScenery(null);
        }
        finally
        {
            _pageDone = null;
            _advanceMark.Visible = false;
            IsShowing = false;
            _root.Visible = false;
            _backgroundFade?.Kill();
            _background.Modulate = _background.Modulate with { A = 1f };
            ModalStack.Instance?.Pop(this);
        }
    }

    /// <summary>Finish the fade-in of the current page, or move on once it is fully shown.</summary>
    public void Advance()
    {
        if (!IsShowing || _pageDone == null) return;
        if (_fade != null)
        {
            if (_pageDone.Task.IsCompleted) return;
            EndFade();
            return;
        }
        Audio.SoundBoard.Instance?.Play("page");
        _pageDone.TrySetResult();
    }

    public override void _Input(InputEvent @event)
    {
        if (!IsShowing || !StoryInput.IsAdvanceKey(@event)) return;
        Advance();
        GetViewport().SetInputAsHandled();
    }

    private void OnRootInput(InputEvent @event)
    {
        if (!StoryInput.IsAdvanceClick(@event)) return;
        Advance();
        _root.AcceptEvent();
    }

    private void SetPage(string paragraph)
    {
        _page.Text = BalancedWrap.Wrap(paragraph, _page.GetThemeFont(FontItem),
            _page.GetThemeFontSize(FontSizeItem), WrapWidth);
        _pad.Modulate = _pad.Modulate with { A = 0f };
    }

    /// <summary>Slide both bars off the screen in the time a page takes to fade.</summary>
    private void SlideBarsOut()
    {
        if (FadeSeconds <= 0f)
        {
            BarReveal = 0f;
            return;
        }
        _barSlide = CreateTween().SetIgnoreTimeScale().SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
        _barSlide.TweenMethod(Callable.From<float>(reveal => BarReveal = reveal), 1f, 0f, FadeSeconds);
    }

    /// <summary>Bring the black behind the page up, or take it down to show the cutscene set. A
    /// scenery on screen covers the black, so it drops at once and the scenery's own fade-out
    /// crossfades into the set.</summary>
    private void ShowBackground(bool shown)
    {
        float alpha = shown ? 1f : 0f;
        _backgroundFade?.Kill();
        _backgroundFade = null;
        if (_scenery != null || SceneryFadeSeconds <= 0f)
        {
            _background.Modulate = _background.Modulate with { A = alpha };
            return;
        }
        _backgroundFade = CreateTween().SetIgnoreTimeScale();
        _backgroundFade.TweenProperty(_background, "modulate:a", alpha, SceneryFadeSeconds);
    }

    /// <summary>Crossfade to <paramref name="scene"/>, or to black when it is null. Completes when the fade ends.</summary>
    private Task ShowScenery(PackedScene? scene)
    {
        if (scene == _sceneryScene) return Task.CompletedTask;
        _sceneryScene = scene;
        var old = _scenery;
        _scenery = null;
        if (scene != null)
        {
            _scenery = scene.Instantiate<CrawlScenery>();
            _sceneryHolder.AddChild(_scenery);
            _scenery.Play();
        }
        if (SceneryFadeSeconds <= 0f || FadeSeconds <= 0f)
        {
            old?.QueueFree();
            return Task.CompletedTask;
        }
        var done = new TaskCompletionSource();
        var tween = CreateTween().SetParallel().SetIgnoreTimeScale();
        if (_scenery != null)
        {
            _scenery.Modulate = _scenery.Modulate with { A = 0f };
            tween.TweenProperty(_scenery, "modulate:a", 1f, SceneryFadeSeconds);
        }
        if (old != null) tween.TweenProperty(old, "modulate:a", 0f, SceneryFadeSeconds);
        else tween.TweenInterval(SceneryFadeSeconds);
        tween.Chain().TweenCallback(Callable.From(() =>
        {
            old?.QueueFree();
            done.TrySetResult();
        }));
        return done.Task;
    }

    /// <summary>Grow the bars from their authored heights until the space between them is a whole
    /// number of <see cref="PictureStep"/>s, so the art shows whole at a whole scale.</summary>
    private void FitBars()
    {
        float spare = _root.Size.Y - _topBarAuthored - _bottomBarAuthored;
        float extra = spare > PictureStep ? spare % PictureStep : 0f;
        float above = Mathf.Floor(extra / 2f);
        _topBarHeight = _topBarAuthored + above;
        _bottomBarHeight = _bottomBarAuthored + extra - above;
        _sceneryHolder.OffsetTop = _topBarHeight;
        _sceneryHolder.OffsetBottom = -_bottomBarHeight;
        _centre.OffsetTop = -_bottomBarHeight;
        BarReveal = _barReveal;
    }

    private Task FadePage(float alpha)
    {
        if (FadeSeconds <= 0f)
        {
            _pad.Modulate = _pad.Modulate with { A = alpha };
            return Task.CompletedTask;
        }
        var done = new TaskCompletionSource();
        var tween = CreateTween().SetIgnoreTimeScale();
        _fade = tween;
        _fadeDone = done;
        _fadeTarget = alpha;
        tween.TweenProperty(_pad, "modulate:a", alpha, FadeSeconds);
        tween.Finished += () => { if (_fade == tween) EndFade(); };
        return done.Task;
    }

    /// <summary>Snap the running fade to its end value and release its waiter.</summary>
    private void EndFade()
    {
        if (_fade == null) return;
        _fade.Kill();
        _fade = null;
        var done = _fadeDone;
        _fadeDone = null;
        _pad.Modulate = _pad.Modulate with { A = _fadeTarget };
        done?.TrySetResult();
    }
}
