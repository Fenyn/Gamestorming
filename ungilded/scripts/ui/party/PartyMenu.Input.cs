using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>The keys. The menu takes them before anything under it, except on the options page, which
/// reads its own and leaves Esc.</summary>
public partial class PartyMenu
{
    private static readonly StringName[] Keys =
    {
        InputNames.UiCancel, InputNames.UiAccept, InputNames.UiUp, InputNames.UiDown, InputNames.UiLeft, InputNames.UiRight,
        InputNames.MenuPrev, InputNames.MenuNext, InputNames.MenuGive,
    };

    public override void _Input(InputEvent e)
    {
        if (!Visible || ReporterOpen) return;
        if (!_aside) _focusBefore = GetViewport().GuiGetFocusOwner();
        foreach (var key in Keys)
        {
            if (Page == PartyPage.Options && key != Keys[0]) return;
            bool held = key != Keys[0] && key != Keys[1];
            if (!e.IsActionPressed(key, allowEcho: held)) continue;
            GetViewport().SetInputAsHandled();
            OnKey(key);
            return;
        }
    }

    private void OnKey(StringName key)
    {
        if (Rolling)
        {
            if (key == Keys[0] || key == Keys[1]) Dice.Skip();
            return;
        }
        ClearOutcome();
        switch ((string)key)
        {
            case InputNames.UiCancel: Back(); break;
            case InputNames.UiAccept: Accept(); break;
            case InputNames.UiUp: LiveList()?.Step(-1); break;
            case InputNames.UiDown: LiveList()?.Step(1); break;
            case InputNames.UiLeft when Page == PartyPage.Spellbook: Spellbook.Turn(-1); break;
            case InputNames.UiRight when Page == PartyPage.Spellbook: Spellbook.Turn(1); break;
            case InputNames.UiLeft or InputNames.MenuPrev: TurnTo(-1); break;
            case InputNames.UiRight or InputNames.MenuNext: TurnTo(1); break;
            case InputNames.MenuGive when Page == PartyPage.Items: BeginGive(); break;
        }
    }

    private PartyRowList? LiveList() => Page switch
    {
        PartyPage.Main => _commands,
        PartyPage.Items => Items.List,
        PartyPage.Actions => Actions.List,
        PartyPage.Equipment => Equipment.Slots,
        PartyPage.Equip => Equipment.Choices,
        PartyPage.KeyItems => KeyItems.List,
        PartyPage.Spellbook => Spellbook.List,
        PartyPage.LevelUp => LevelUp.Choosing ? LevelUp.List : null,
        PartyPage.Journal => Journal.List,
        PartyPage.Quit => _quitRows,
        _ => null,
    };

    private void Accept()
    {
        if (Page is PartyPage.Use or PartyPage.Give) Confirm();
        else if (Page == PartyPage.Treat) _ = Treat();
        else if (Page == PartyPage.Read) Back();
        else if (Page == PartyPage.LevelUp) AcceptLevel();
        else if (Page != PartyPage.Journal) LiveList()?.Choose();
    }

    private void TurnTo(int by)
    {
        if (Page is PartyPage.Quit or PartyPage.Actions or PartyPage.Journal or PartyPage.KeyItems or PartyPage.Read || Party.Count < 2) return;
        StepHero(by);
    }

    private void ShowHints() => _hints.Show(HintsFor(Page));

    private IEnumerable<(StringName, string)> HintsFor(PartyPage page)
    {
        if (Rolling)
        {
            yield return (InputNames.UiAccept, "Skip");
            yield break;
        }
        if (page is PartyPage.Main or PartyPage.Quit) yield return (InputNames.UiAccept, "Select");
        if (page == PartyPage.Items && AnyoneHelped) yield return (InputNames.UiAccept, "Use");
        if (page == PartyPage.Items && CanGiveLit) yield return (InputNames.MenuGive, "Give");
        if (page == PartyPage.Use && Helps(Stage.Index)) yield return (InputNames.UiAccept, "Drink");
        if (page == PartyPage.Actions && AnyoneTreated) yield return (InputNames.UiAccept, "Use");
        if (page == PartyPage.Treat && Treats(Stage.Index)) yield return (InputNames.UiAccept, "Treat");
        if (page == PartyPage.Give) yield return (InputNames.UiAccept, "Give");
        if (page == PartyPage.Equipment && Equipment.CanChange) yield return (InputNames.UiAccept, "Change");
        if (page == PartyPage.Equip) yield return (InputNames.UiAccept, Equipment.LitChoice?.Item == null ? Equipment.TakeOff : "Equip");
        if (page == PartyPage.KeyItems && KeyItems.CanRead) yield return (InputNames.UiAccept, "Read");
        if (page == PartyPage.LevelUp) yield return (InputNames.UiAccept, LevelUp.Choosing ? "Choose" : LevelUp.Done ? "Continue" : "Level Up");
        if (page == PartyPage.Spellbook && Spellbook.Sections.Count > 1)
        {
            yield return (InputNames.UiLeft, "Previous");
            yield return (InputNames.UiRight, "Next");
        }
        yield return (InputNames.UiCancel, page == PartyPage.Main ? "Close" : "Back");
    }
}
