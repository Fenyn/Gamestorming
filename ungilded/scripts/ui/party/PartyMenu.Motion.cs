using Godot;

namespace Ungilded.UI;

/// <summary>How a page comes in. Keys work from the first frame: a move only draws, and the next key can cut it short.</summary>
public partial class PartyMenu
{
    private Tween? _commandMove;

    private void EnterPage(PartyPage page, PartyPage was)
    {
        switch (page)
        {
            case PartyPage.Items when was == PartyPage.Main: Enter(Items, Items.List, GetNode<AccentRule>("%BagAccent")); break;
            case PartyPage.Actions when was == PartyPage.Main: Enter(Actions, Actions.List, Actions.GetNode<AccentRule>("%ActionAccent")); break;
            case PartyPage.KeyItems when was == PartyPage.Main: Enter(KeyItems, KeyItems.List, KeyItems.GetNode<AccentRule>("%KeyAccent")); break;
            case PartyPage.Read: MenuMotion.SlideIn(KeyItems); break;
            case PartyPage.Equipment: Equipment.Enter(); break;
            case PartyPage.Status: Enter(Status, null, Status.GetNode<AccentRule>("%StatusAccent")); break;
            case PartyPage.LevelUp: LevelUp.Enter(); break;
            case PartyPage.Spellbook: Spellbook.Enter(); break;
            case PartyPage.Journal: Enter(Journal, Journal.List); break;
            case PartyPage.Quit: Enter(_quitPage, _quitRows); break;
            case PartyPage.Main when was is PartyPage.Status or PartyPage.Equipment or PartyPage.LevelUp or PartyPage.Spellbook or PartyPage.Journal or PartyPage.Options:
                MenuMotion.FadeIn(_commandPanel);
                break;
        }

        static void Enter(Control panel, PartyRowList? rows, AccentRule? accent = null)
        {
            MenuMotion.SlideIn(panel);
            rows?.Enter();
            accent?.Wipe();
        }
    }

    /// <summary>The command column stands alone, or moves aside for a page.</summary>
    private void MoveCommands(Vector2 column)
    {
        var place = new Vector2(column.X, _commandPanel.Position.Y);
        _commandMove?.Kill();
        _commandMove = CreateTween().SetParallel().SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
        _commandMove.TweenProperty(_commandPanel, "position", place, MenuMotion.Seconds(_commandPanel, "slide"));
        _commandMove.TweenProperty(_commandPanel, "size:x", column.Y, MenuMotion.Seconds(_commandPanel, "slide"));
    }
}
