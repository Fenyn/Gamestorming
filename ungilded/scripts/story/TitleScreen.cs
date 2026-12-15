using Godot;

namespace Ungilded.Story;

/// <summary>Title screen: the title art, Prologue, Tutorial, Freeplay and Quit.</summary>
public partial class TitleScreen : Control
{
    /// <summary>Scene the Prologue button loads: the opening on the field, fights unscripted.</summary>
    [Export(PropertyHint.File, "*.tscn")] public string PrologueScenePath { get; set; } = "";

    /// <summary>Scene the Tutorial button loads: the same opening with the taught fights.</summary>
    [Export(PropertyHint.File, "*.tscn")] public string TutorialScenePath { get; set; } = "";

    [Export(PropertyHint.File, "*.tscn")] public string FreeplayScenePath { get; set; } = "";

    private Button _prologue = null!;

    public override void _Ready()
    {
        _prologue = GetNode<Button>("%Prologue");
        _prologue.Pressed += StartPrologue;
        GetNode<Button>("%Tutorial").Pressed += StartTutorial;
        GetNode<Button>("%Freeplay").Pressed += () => GetTree().ChangeSceneToFile(FreeplayScenePath);
        GetNode<Button>("%Quit").Pressed += Quit;
        _prologue.GrabFocus();
    }

    public void StartPrologue() => Start(PrologueScenePath, nameof(PrologueScenePath));

    public void StartTutorial() => Start(TutorialScenePath, nameof(TutorialScenePath));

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
