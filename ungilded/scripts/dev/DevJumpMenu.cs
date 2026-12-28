using System;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story;
using Ungilded.UI;
using Ungilded.Freeplay;
using Ungilded.Terrain;

namespace Ungilded.Dev;

/// <summary>
/// Debug builds only: freeplay testing controls, the homestead, and jumps to story beats, the spell range or the brawl room.
/// Pauses the tree while open. Freeplay owns its commands; this autoload only routes them.
/// </summary>
public partial class DevJumpMenu : CanvasLayer
{
    public static DevJumpMenu? Instance { get; private set; }
    [Export(PropertyHint.File, "*.tscn")] public string FreeplayScenePath { get; set; } = "";
    [Export(PropertyHint.File, "*.tscn")] public string HomesteadScenePath { get; set; } = "";
    [Export] public Button HomesteadButton { get; set; } = null!;
    [Export(PropertyHint.File, "*.tscn")] public string PrologueScenePath { get; set; } = "";
    [Export(PropertyHint.File, "*.tscn")] public string TitleScenePath { get; set; } = "";
    [Export(PropertyHint.File, "*.tscn")] public string SpellRangeScenePath { get; set; } = "";
    [Export] public Button SpellRangeButton { get; set; } = null!;
    [Export(PropertyHint.File, "*.tscn")] public string BrawlRoomScenePath { get; set; } = "";
    [Export] public Button BrawlRoomButton { get; set; } = null!;

    /// <summary>Models or sprites for the scenery of the maps built from now on.</summary>
    [Export] public Button SceneryButton { get; set; } = null!;

    /// <summary>A hidden button each beat's entry is copied from.</summary>
    [Export] public Button? BeatTemplate { get; set; }

    /// <summary>The outer world's maps, by screen id, and the name on each one's button. The party starts at the map's exit A.</summary>
    [Export] public Godot.Collections.Dictionary<string, string> OuterMaps { get; set; } = new();

    /// <summary>Starts inside the lower ward, one for each story step.</summary>
    [Export] public Godot.Collections.Array<WardJump> WardJumps { get; set; } = new();

    public bool IsOpen => Visible;

    private Container _entries = null!;
    private Button _title = null!;
    private PackedScene? _prologue;
    private bool _loading;

    /// <summary>Milliseconds of a frame after which no further file of the Prologue loads.</summary>
    private const double FileFrameMs = 25;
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
        HomesteadButton.Pressed += () => OpenScene(HomesteadScenePath);
        _entries = GetNode<Container>("%Entries");
        _title = GetNode<Button>("%Title");
        _title.Pressed += () => Jump(null);
        SpellRangeButton.Pressed += () => OpenScene(SpellRangeScenePath);
        SceneryButton.ButtonPressed = Props.SceneryCatalog.On;
        SceneryButton.Toggled += on => Props.SceneryCatalog.On = on;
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
        RefreshFreeplay();
        _tabs.CurrentTab = 0;
        // Two pause overlays must not compete for Escape or unpause each other's scenes.
        if (PauseMenu.Instance?.IsOpen == true) PauseMenu.Instance.Close();
        _pausedBefore = GetTree().Paused;
        _focusBefore = GetViewport().GuiGetFocusOwner();
        GetTree().Paused = true;
        Show();
        UiFocus.Grab(GetNode<Button>("%CloseDebug"));
        if (_prologue == null && !_loading) _ = LoadBeats();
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

    /// <summary>Load the Prologue scene over the coming frames, then add one button per beat. Loaded at once,
    /// it held the title screen for over 5 seconds.</summary>
    private async Task LoadBeats()
    {
        _loading = true;
        var status = AddEntry("Loading");
        status.Disabled = true;
        try
        {
            var files = new SceneFiles(PrologueScenePath);
            await new StagedWork(files.Steps()).OverFrames(this, FileFrameMs, () => status.Text = $"Loading  {files.Share:P0}");
            if (IsInsideTree()) AddBeats(files.Scene);
        }
        catch (Exception e)
        {
            GD.PushError($"[DevJump] {PrologueScenePath}: {e}");
        }
        finally
        {
            _loading = false;
            if (IsInstanceValid(status)) status.QueueFree();
        }
    }

    private void AddBeats(PackedScene? prologue)
    {
        if (BeatTemplate == null || prologue?.Instantiate() is not PrologueDirector director)
        {
            GD.PushError($"[DevJump] BeatTemplate is not set or {PrologueScenePath} has no PrologueDirector root.");
            return;
        }
        _prologue = prologue;
        for (int i = 0; i < director.Beats.Count; i++)
        {
            // The menu opens Story mode.
            var opening = director.StartsInLowerWard ? PrologueOpening.LowerWard : PrologueOpening.Sewer;
            if (director.Beats[i].TutorialOnly) continue;
            int beat = i;
            if (director.Beats[i].CountsSteps)
            {
                foreach (var start in WardJumps) AddEntry($"Ward  {start.Label}", () => Jump(beat, ward: start));
                continue;
            }
            // The other start's beats, and the one that only ends the ward.
            if (director.Beats[i].Opening != PrologueOpening.Either && (director.Beats[i].Opening != opening || director.Beats[i].EndsField)) continue;
            AddEntry($"{i}  {Label(director.Beats[i])}", () => Jump(beat));
            if (!director.Beats[i].OutsideWalls) continue;
            foreach (var (screen, name) in OuterMaps) AddEntry($"Map  {name}", () => Jump(beat, screen));
        }
        director.Free();
    }

    private Button AddEntry(string text, Action? pressed = null)
    {
        var button = (Button)BeatTemplate!.Duplicate();
        button.Text = text;
        button.Visible = true;
        if (pressed != null) button.Pressed += pressed;
        _entries.AddChild(button);
        return button;
    }

    private static string Label(PrologueBeat beat) =>
        beat.OutsideWalls ? "Outer world" : beat.Picture != null ? "Ridge" : beat.Kind == BeatKind.Encounter ? $"Encounter {beat.Encounter}" : beat.Sequence?.Id ?? beat.Describe();

    /// <summary>Load the title (null) or a fresh Prologue that starts at <paramref name="beat"/>, on the outer map
    /// <paramref name="screen"/> when one is named, or at a step of the lower ward.</summary>
    private void Jump(int? beat, string screen = "", WardJump? ward = null)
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
        if (ward != null) (director.StartSteps, director.StartPlace) = (ward.Done, ward.Place(director.Beats[start].StartScreen));
        if (screen.Length > 0)
        {
            var there = (PrologueBeat)director.Beats[start].Duplicate();
            (there.StartScreen, there.StartExit, there.PartyAsleep) = (screen, "A", false);
            director.Beats = director.Beats.Duplicate();
            director.Beats[start] = there;
        }
        GetTree().ChangeSceneToNode(director);
    }
}
