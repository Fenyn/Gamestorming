using Godot;
using Ungilded.Autoload;
using Ungilded.UI;

namespace Ungilded.Story;

/// <summary>Esc opens the party menu while the party is free on the field. The field holds the party
/// through every beat, fight, jump and climb, so none of them can have the menu over it.</summary>
public partial class PrologueDirector
{
    /// <summary>The menu in this scene. Empty leaves Esc alone.</summary>
    [Export] public PartyMenu? PartyMenu { get; set; }

    private bool PartyMenuOpen => PartyMenu is { IsOpen: true };

    /// <summary>The heroes the menu shows. The scene's own runner carries them, also when a test wraps it.</summary>
    private IPartySource? PartySource => EncounterRunnerNode as IPartySource;

    public bool CanOpenPartyMenu => PartyMenu is { IsOpen: false } && PartySource != null && Fade.IsClear
        && LiveField is FieldStage { Segment: { Blocked: false, PendingFight: null } }
        && !GetTree().Paused && ModalStack.Instance?.IsOpen != true;

    public override void _UnhandledInput(InputEvent e)
    {
        if (!e.IsActionPressed(InputNames.UiCancel) || !CanOpenPartyMenu) return;
        GetViewport().SetInputAsHandled();
        PartyMenu!.Open(PartySource!);
    }

    private void WirePartyMenu()
    {
        if (PartyMenu == null) return;
        PartyMenu.PartyChanged += () => { if (LiveField != null) ShowParty(LiveField, false); };
        PartyMenu.QuitConfirmed += () => { if (TitleScenePath.Length > 0) GetTree().ChangeSceneToFile(TitleScenePath); };
    }
}
