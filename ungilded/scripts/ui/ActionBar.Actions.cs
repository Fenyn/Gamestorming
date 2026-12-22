using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>The turn's actions: the menu's top row, and the same row above the hero card while the
/// menu is closed for aiming or an action plays out.</summary>
public partial class ActionBar
{
    private ActionTrack _menuTrack = null!;
    private ActionTrack _aimTrack = null!;
    private PanelContainer _aimPanel = null!;
    private TurnActionsView _turn = new();

    /// <summary>The action row on screen.</summary>
    public ActionTrack Track => MenuShown ? _menuTrack : _aimTrack;

    /// <summary>The panel that holds <see cref="Track"/>.</summary>
    public Control TrackPanel => MenuShown ? _bar : _aimPanel;

    private void WireTracks()
    {
        _menuTrack = GetNode<ActionTrack>("%MenuTrack");
        _aimTrack = GetNode<ActionTrack>("%AimTrack");
        _aimPanel = GetNode<PanelContainer>("%AimPanel");
        _aimPanel.MinimumSizeChanged += Redock;
        _aimPanel.VisibilityChanged += Redock;
    }

    private void RenderTracks(TurnActionsView turn)
    {
        _turn = turn;
        _menuTrack.Render(turn);
        _aimTrack.Render(turn);
    }

    public void PreviewMove(int actions) => PreviewSpend(actions, _turn.ExtraStrides);

    public void PreviewStrike(int actions) => PreviewSpend(actions, _turn.ExtraStrikes);

    /// <summary>Hollow the actions a spell or ability would spend. A quickened action limited to
    /// certain actions is left out.</summary>
    public void PreviewAbility(int actions) => PreviewSpend(actions, _turn.ExtraAnything);

    private void PreviewSpend(int actions, bool extraPays)
    {
        _menuTrack.Preview(actions, extraPays);
        _aimTrack.Preview(actions, extraPays);
    }

    /// <summary>Above the hero card, right edges flush; in the menu's place while the card is hidden.</summary>
    private void PlaceAimPanel()
    {
        var size = _aimPanel.GetCombinedMinimumSize();
        _aimPanel.Size = size;
        if (DockCard is { } card && card.IsVisibleInTree())
        {
            var rect = card.GetGlobalRect();
            _aimPanel.Position = (new Vector2(rect.End.X - size.X, rect.Position.Y - SideGap - size.Y) - GetGlobalRect().Position).Round();
            return;
        }
        _aimPanel.Position = new Vector2(FallbackMargins.X, Size.Y - FallbackMargins.Y - size.Y).Round();
    }
}
