using Godot;
using Ungilded.UI;

namespace Ungilded.Story;

/// <summary>Title screen: the title art over the main page (Story, Tutorial, Freeplay, Options and
/// Quit) or the chapter list, and the options, which take the whole screen. Esc goes back.</summary>
public partial class TitleScreen : Control
{
    /// <summary>Scene the Prologue chapter loads: the opening on the field, fights unscripted.</summary>
    [Export(PropertyHint.File, "*.tscn")] public string PrologueScenePath { get; set; } = "";

    /// <summary>Scene the Tutorial button loads: the same opening with the taught fights.</summary>
    [Export(PropertyHint.File, "*.tscn")] public string TutorialScenePath { get; set; } = "";

    [Export(PropertyHint.File, "*.tscn")] public string FreeplayScenePath { get; set; } = "";

    private Control _main = null!, _chapters = null!, _options = null!, _stack = null!;
    private Button _story = null!, _prologue = null!, _optionsButton = null!;
    private OptionsPanel _optionsPanel = null!;

    public override void _Ready()
    {
        _stack = GetNode<Control>("%Stack");
        _main = GetNode<Control>("%MainPage");
        _chapters = GetNode<Control>("%ChaptersPage");
        _options = GetNode<Control>("%OptionsPage");
        _story = GetNode<Button>("%Story");
        _prologue = GetNode<Button>("%Prologue");
        _optionsButton = GetNode<Button>("%Options");
        _optionsPanel = GetNode<OptionsPanel>("%OptionsPanel");
        _story.Pressed += OpenChapters;
        _prologue.Pressed += StartPrologue;
        GetNode<Button>("%Tutorial").Pressed += StartTutorial;
        GetNode<Button>("%Freeplay").Pressed += () => GetTree().ChangeSceneToFile(FreeplayScenePath);
        _optionsButton.Pressed += OpenOptions;
        GetNode<Button>("%Quit").Pressed += Quit;
        GetNode<Button>("%ChaptersBack").Pressed += Back;
        _optionsPanel.BackPressed += Back;
        ShowPage(_main);
        _story.GrabFocus();
    }

    public void StartPrologue() => Start(PrologueScenePath, nameof(PrologueScenePath));

    public void StartTutorial() => Start(TutorialScenePath, nameof(TutorialScenePath));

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
        GetTree().ChangeSceneToFile(path);
    }

    private void Quit() => GetTree().Quit();
}
