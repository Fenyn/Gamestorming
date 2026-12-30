using System;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Terrain;

namespace Ungilded.UI;

/// <summary>
/// Covers a change of scene: the next scene's files load a few a frame and the bar shows how many
/// are in. A scene that is an <see cref="ILoadsInSteps"/> then builds behind the screen and moves the
/// rest of the bar. All input stops here while it is up. When a load fails the error is logged and the
/// player is back on the scene that asked, or on the way-back scene when that one is gone.
/// </summary>
public partial class LoadingScreen : CanvasLayer
{
    /// <summary>Milliseconds of a frame after which no further file loads.</summary>
    private const double FileFrameMs = 25;

    /// <summary>Share of the bar for the files of a scene that builds more once it is in the tree.</summary>
    [Export] public float FilesShare { get; set; } = 0.6f;

    [Export] public float FadeSeconds { get; set; } = 0.25f;

    /// <summary>Time the bar takes to catch up with the work done, so a jump reads as movement.</summary>
    [Export] public float CatchUpSeconds { get; set; } = 0.15f;

    /// <summary>The screen that is up, or null.</summary>
    public static LoadingScreen? Current { get; private set; }

    /// <summary>The share of the load done, 0 to 1.</summary>
    public float Progress { get; private set; }

    private Control _root = null!;
    private ProgressBar _bar = null!;

    /// <summary>Change to the scene at <paramref name="path"/> behind a new <paramref name="screen"/>.
    /// Does nothing while another load is up. Wait for <see cref="Gone"/> first where one can be.</summary>
    public static void Change(PackedScene screen, SceneTree tree, string path, string wayBack)
    {
        if (Current != null)
        {
            GD.PushWarning($"[Loading] {path} was not opened, because another load is up.");
            return;
        }
        var loading = Open(screen, tree);
        _ = loading.Run(tree, path, wayBack);
    }

    /// <summary>Wait until no loading screen is up. False when <paramref name="waiting"/> left the tree first. Throws when the screen
    /// stays up too long.</summary>
    public static async Task<bool> Gone(Node waiting)
    {
        const ulong LimitMs = 60_000;
        var tree = waiting.GetTree();
        ulong start = Time.GetTicksMsec();
        while (Current != null)
        {
            if (Time.GetTicksMsec() - start > LimitMs) throw new TimeoutException("the loading screen stayed up");
            await NextFrame(tree);
            if (!IsInstanceValid(waiting) || !waiting.IsInsideTree()) return false;
        }
        return true;
    }

    /// <summary>Run <paramref name="work"/> behind a new <paramref name="screen"/>, with no change of scene.
    /// The work takes a report of its share done, 0 to 1, and handles its own faults.</summary>
    public static async Task Cover(PackedScene screen, SceneTree tree, Func<Action<float>, Task> work)
    {
        if (Current != null) return;
        var loading = Open(screen, tree);
        try
        {
            await loading.Drawn(tree);
            await work(loading.Advance);
            await loading.Fill(tree);
        }
        finally
        {
            if (IsInstanceValid(loading) && loading.IsInsideTree()) loading.Close();
        }
    }

    private static LoadingScreen Open(PackedScene screen, SceneTree tree)
    {
        var loading = screen.Instantiate<LoadingScreen>();
        Current = loading;
        tree.Root.AddChild(loading);
        return loading;
    }

    public override void _Ready()
    {
        _root = GetNode<Control>("%Root");
        _bar = GetNode<ProgressBar>("%Bar");
        ModalStack.Instance?.Push(this);
        GetViewport().GuiReleaseFocus();
    }

    public override void _ExitTree()
    {
        if (Current == this) Current = null;
    }

    public override void _Input(InputEvent e) => GetViewport().SetInputAsHandled();

    public override void _Process(double delta) =>
        _bar.Value = Mathf.MoveToward(_bar.Value, Progress, delta * Math.Max(Progress - _bar.Value, 0.2) / CatchUpSeconds);

    private async Task Run(SceneTree tree, string path, string wayBack)
    {
        var asked = tree.CurrentScene;
        try
        {
            await Drawn(tree);
            var scene = (await LoadFiles(path)).Instantiate();
            var rest = (scene as ILoadsInSteps)?.LoadBehind(done => Advance(Mathf.Lerp(FilesShare, 1f, done)));
            Advance(rest == null ? 1f : FilesShare);
            var error = tree.ChangeSceneToNode(scene);
            if (error != Error.Ok) throw new InvalidOperationException($"the scene change failed: {error}");
            if (rest != null) await rest;
            await Fill(tree);
        }
        catch (Exception e)
        {
            GD.PushError($"[Loading] {path}: {e}");
            if (tree.CurrentScene != asked) tree.ChangeSceneToFile(wayBack);
        }
        if (IsInstanceValid(this) && IsInsideTree()) Close();
    }

    private async Task<PackedScene> LoadFiles(string path)
    {
        var files = new SceneFiles(path);
        await new StagedWork(files.Steps()).OverFrames(this, FileFrameMs, () => Advance(files.Share * FilesShare));
        return files.Scene ?? throw new InvalidOperationException("the scene did not load");
    }

    /// <summary>Two frames, so the screen is drawn before any work can hold a frame.</summary>
    private async Task Drawn(SceneTree tree)
    {
        await NextFrame(tree);
        await NextFrame(tree);
    }

    /// <summary>Everything is in: let the bar reach its end.</summary>
    private async Task Fill(SceneTree tree)
    {
        Advance(1f);
        while (IsInstanceValid(this) && _bar.Value < 1) await NextFrame(tree);
    }

    /// <summary>The bar never moves back.</summary>
    private void Advance(float done) => Progress = Mathf.Clamp(done, Progress, 1f);

    private void Close()
    {
        SetProcessInput(false);
        ModalStack.Instance?.Pop(this);
        Current = null;
        var fade = CreateTween();
        fade.TweenProperty(_root, "modulate:a", 0f, FadeSeconds);
        fade.TweenCallback(Callable.From(QueueFree));
    }

    private static async Task NextFrame(SceneTree tree) => await tree.ToSignal(tree, SceneTree.SignalName.ProcessFrame);
}
