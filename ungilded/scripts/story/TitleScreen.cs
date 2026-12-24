using Godot;
using Ungilded.UI;

namespace Ungilded.Story;

/// <summary>Title screen: the title art over the main page (Continue while there is a
/// save, Story, Freeplay, Options and Quit) or the chapter list, and the options, which take the whole screen. Esc goes back.</summary>
public partial class TitleScreen : Control
{
    /// <summary>Scene the Prologue chapter loads: the opening on the field, fights unscripted.</summary>
    [Export(PropertyHint.File, "*.tscn")] public string PrologueScenePath { get; set; } = "";

    [Export(PropertyHint.File, "*.tscn")] public string FreeplayScenePath { get; set; } = "";

    /// <summary>Covers the load of a chapter or of Freeplay.</summary>
    [Export] public PackedScene LoadingScene { get; set; } = null!;

    private Control _main = null!, _chapters = null!, _options = null!, _stack = null!;
    private Button _continue = null!, _story = null!, _prologue = null!, _optionsButton = null!;
    private OptionsPanel _optionsPanel = null!;

    public override void _Ready()
    {
        _stack = GetNode<Control>("%Stack");
        _main = GetNode<Control>("%MainPage");
        _chapters = GetNode<Control>("%ChaptersPage");
        _options = GetNode<Control>("%OptionsPage");
        _continue = GetNode<Button>("%Continue");
        _story = GetNode<Button>("%Story");
        _prologue = GetNode<Button>("%Prologue");
        _optionsButton = GetNode<Button>("%Options");
        _optionsPanel = GetNode<OptionsPanel>("%OptionsPanel");
        _continue.Visible = StorySaves.Read() != null;
        _continue.Pressed += Continue;
        _story.Pressed += OpenChapters;
        _prologue.Pressed += StartPrologue;
        GetNode<Button>("%Freeplay").Pressed += () => Start(FreeplayScenePath, nameof(FreeplayScenePath));
        _optionsButton.Pressed += OpenOptions;
        GetNode<Button>("%Quit").Pressed += Quit;
        GetNode<Button>("%ChaptersBack").Pressed += Back;
        _optionsPanel.BackPressed += Back;
        ShowPage(_main);
        (_continue.Visible ? _continue : _story).GrabFocus();
    }

    public void StartPrologue()
    {
        StorySaves.OpenNext(null);
        Start(PrologueScenePath, nameof(PrologueScenePath));
    }

    private void Continue()
    {
        if (StorySaves.Read() is not { } save) return;
        StorySaves.OpenNext(save);
        Start(PrologueScenePath, nameof(PrologueScenePath));
    }

    private void OpenChapters()
    {
        ShowPage(_chapters);
        UiFocus.Grab(_prologue);
    }

    private void OpenOptions()
    {
        ShowPage(_options);
        _optionsPanel.Open();
    }

    private void Back()
    {
        var from = _options.Visible ? _optionsButton : _story;
        ShowPage(_main);
        UiFocus.Grab(from);
    }

    private void ShowPage(Control page)
    {
        foreach (var each in new[] { _main, _chapters, _options }) each.Visible = each == page;
        _stack.Visible = page != _options;
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (_main.IsVisibleInTree() || !e.IsActionPressed(InputNames.UiCancel)) return;
        Back();
        GetViewport().SetInputAsHandled();
    }

    private void Start(string path, string export)
    {
        if (path.Length == 0)
        {
            GD.PushError($"[Title] {export} is not set.");
            return;
        }
        LoadingScreen.Change(LoadingScene, GetTree(), path, SceneFilePath);
    }

    private void Quit() => GetTree().Quit();
}
