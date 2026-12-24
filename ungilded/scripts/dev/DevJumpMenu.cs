using Godot;
using Ungilded.Story;
using Ungilded.UI;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

/// <summary>
/// Debug builds only: freeplay testing controls and jumps to story beats, the spell range or the brawl room.
/// Pauses the tree while open. Freeplay owns its commands; this autoload only routes them.
/// </summary>
public partial class DevJumpMenu : CanvasLayer
{
    public static DevJumpMenu? Instance { get; private set; }
    [Export(PropertyHint.File, "*.tscn")] public string FreeplayScenePath { get; set; } = "";
    [Export(PropertyHint.File, "*.tscn")] public string PrologueScenePath { get; set; } = "";
    [Export(PropertyHint.File, "*.tscn")] public string TitleScenePath { get; set; } = "";
    [Export(PropertyHint.File, "*.tscn")] public string SpellRangeScenePath { get; set; } = "";
    [Export] public Button SpellRangeButton { get; set; } = null!;
    [Export(PropertyHint.File, "*.tscn")] public string BrawlRoomScenePath { get; set; } = "";
    [Export] public Button BrawlRoomButton { get; set; } = null!;

    /// <summary>A hidden button each beat's entry is copied from.</summary>
    [Export] public Button? BeatTemplate { get; set; }

    public bool IsOpen => Visible;

    private Container _entries = null!;
    private Button _title = null!;
    private PackedScene? _prologue;
    private bool _pausedBefore;
    private Control? _focusBefore;
    private FreeplayDebugPanel _freeplayPanel = null!;
    private FreeplayDirector? _freeplay;
    private TabContainer _tabs = null!;

    public override void _ExitTree()
    {
        if (Instance == this) Instance = null;
        if (Visible) GetTree().Paused = _pausedBefore;
    }

    public void BindFreeplay(FreeplayDirector host) => _freeplay = host;
    public void UnbindFreeplay(FreeplayDirector host)
    {
        if (_freeplay != host) return;
        _freeplay = null;
        if (Visible) RefreshFreeplay();
    }

    private void RefreshFreeplay(string result = "")
    {
        var state = _freeplay?.DebugState()
            ?? new(false, false, false, false, false, 1, 10, "Open Freeplay to edit its progression and expedition.");
        GetNode<Button>("%OpenFreeplay").Visible = !state.Available;
        _freeplayPanel.Present(state, result);
    }

    public override void _Ready()
    {
        if (!OS.IsDebugBuild())
        {
            QueueFree();
            return;
        }
        Instance = this;
        _tabs = GetNode<TabContainer>("%DebugTabs");
        _freeplayPanel = GetNode<FreeplayDebugPanel>("%FreeplayPanel");
        _freeplayPanel.CommandRequested += (command, amount) =>
            RefreshFreeplay(_freeplay?.ExecuteDebugCommand(command, amount) ?? "Open Freeplay first.");
        GetNode<Button>("%CloseDebug").Pressed += Close;
        GetNode<Button>("%OpenFreeplay").Pressed += () => OpenScene(FreeplayScenePath);
        _entries = GetNode<Container>("%Entries");
        _title = GetNode<Button>("%Title");
        _title.Pressed += () => Jump(null);
        SpellRangeButton.Pressed += () => OpenScene(SpellRangeScenePath);
        BrawlRoomButton.Pressed += () => OpenScene(BrawlRoomScenePath);
        Hide();
    }

    private void OpenScene(string path)
    {
        _pausedBefore = false;
        _focusBefore = null;
        Close();
        PauseMenu.Instance?.Close();
        GetTree().ChangeSceneToFile(path);
    }

    public override void _Input(InputEvent e)
    {
        if (e.IsActionPressed(InputNames.DevJump))
        {
            if (Visible) Close();
            else Open();
            GetViewport().SetInputAsHandled();
        }
        else if (Visible && e.IsActionPressed(InputNames.UiCancel))
        {
            Close();
            GetViewport().SetInputAsHandled();
        }
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (Visible) GetViewport().SetInputAsHandled();
    }

    public void Open()
    {
        if (Visible) return;
        if (_prologue == null) LoadBeats();
        RefreshFreeplay();
        _tabs.CurrentTab = 0;
        // Two pause overlays must not compete for Escape or unpause each other's scenes.
        if (PauseMenu.Instance?.IsOpen == true) PauseMenu.Instance.Close();
        _pausedBefore = GetTree().Paused;
        _focusBefore = GetViewport().GuiGetFocusOwner();
        GetTree().Paused = true;
        Show();
        UiFocus.Grab(GetNode<Button>("%CloseDebug"));
    }

    public void Close()
    {
        if (!Visible) return;
        _freeplayPanel.CancelConfirmation();
        Hide();
        GetTree().Paused = _pausedBefore;
        if (_focusBefore != null && IsInstanceValid(_focusBefore) && _focusBefore.IsVisibleInTree()) _focusBefore.GrabFocus();
        _focusBefore = null;
    }

    /// <summary>Load the Prologue scene and add one button per beat. False when it does not load.</summary>
    private bool LoadBeats()
    {
        _prologue = ResourceLoader.Load<PackedScene>(PrologueScenePath);
        if (BeatTemplate == null || _prologue?.Instantiate() is not PrologueDirector director)
        {
            GD.PushError($"[DevJump] BeatTemplate is not set or {PrologueScenePath} has no PrologueDirector root.");
            _prologue = null;
            return false;
        }
        for (int i = 0; i < director.Beats.Count; i++)
        {
            // The menu opens Story mode.
            if (director.Beats[i].TutorialOnly) continue;
            int beat = i;
            var button = (Button)BeatTemplate.Duplicate();
            button.Text = $"{i}  {Label(director.Beats[i])}";
            button.Visible = true;
            button.Pressed += () => Jump(beat);
            _entries.AddChild(button);
        }
        director.Free();
        return true;
    }

    private static string Label(PrologueBeat beat) =>
        beat.Kind == BeatKind.Encounter ? $"Encounter {beat.Encounter}" : beat.Sequence?.Id ?? beat.Describe();

    /// <summary>Load the title (null) or a fresh Prologue that starts at <paramref name="beat"/>.</summary>
    private void Jump(int? beat)
    {
        _pausedBefore = false;
        _focusBefore = null;
        Close();
        PauseMenu.Instance?.Close();
        if (beat is not { } start)
        {
            GetTree().ChangeSceneToFile(TitleScenePath);
            return;
        }
        var director = _prologue!.Instantiate<PrologueDirector>();
        director.StartBeat = start;
        GetTree().ChangeSceneToNode(director);
    }
}
