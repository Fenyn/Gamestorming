using Godot;
using Ungilded.Homestead;
using Ungilded.UI;

namespace Ungilded.Story;

/// <summary>The Freeplay pages: go on with the save or start a new game, and the question before a new game takes the save's place.</summary>
public partial class TitleScreen
{
    private Control _freeplayPage = null!, _replacePage = null!;
    private Button _freeplay = null!, _goOn = null!, _newGame = null!, _keepSave = null!;
    private Label _saveNote = null!;

    private void WireFreeplay()
    {
        _freeplayPage = GetNode<Control>("%FreeplayPage");
        _replacePage = GetNode<Control>("%ReplacePage");
        _freeplay = GetNode<Button>("%Freeplay");
        _goOn = GetNode<Button>("%FreeplayContinue");
        _newGame = GetNode<Button>("%FreeplayNew");
        _keepSave = GetNode<Button>("%ReplaceNo");
        _saveNote = GetNode<Label>("%FreeplayNote");
        _freeplay.Visible = FreeplayStart.InBuild;
        _freeplay.Pressed += OpenFreeplay;
        _goOn.Pressed += () => FreeplayStart.Continue(LoadingScene, GetTree(), SceneFilePath);
        _newGame.Pressed += AskToReplace;
        _keepSave.Pressed += Back;
        GetNode<Button>("%ReplaceYes").Pressed += StartNewFreeplay;
        GetNode<Button>("%FreeplayBack").Pressed += Back;
    }

    private void OpenFreeplay()
    {
        if (FreeplayStart.Look(out _) == SaveFound.None) StartNewFreeplay();
        else ShowFreeplay(_goOn);
    }

    private void ShowFreeplay(Button lit)
    {
        var saved = FreeplayStart.Look(out string? homeName);
        _goOn.Disabled = saved != SaveFound.Usable;
        _goOn.FocusMode = _goOn.Disabled ? FocusModeEnum.None : FocusModeEnum.All;
        ShowNote(saved switch
        {
            SaveFound.Newer => "Save from a newer version",
            SaveFound.Unreadable => "Your save can't be read",
            _ => homeName ?? ""
        });
        ShowPage(_freeplayPage);
        UiFocus.Grab(_goOn.Disabled ? _newGame : lit);
    }

    private void ShowNote(string text) => (_saveNote.Text, _saveNote.Visible) = (text, text.Length > 0);

    private void AskToReplace()
    {
        ShowPage(_replacePage);
        UiFocus.Grab(_keepSave);
    }

    private void StartNewFreeplay()
    {
        if (FreeplayStart.NewGame(LoadingScene, GetTree(), SceneFilePath)) return;
        ShowFreeplay(_newGame);
        ShowNote("Your save can't be moved");
    }
}
