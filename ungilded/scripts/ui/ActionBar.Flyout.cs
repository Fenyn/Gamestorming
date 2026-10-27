using System.Linq;
using Ungilded.Combat;

namespace Ungilded.UI;

public partial class ActionBar
{
    /// <summary>The sub-menu the flyout shows, or null when it is closed.</summary>
    private ActionMenuGroup? _openGroup;

    /// <summary>When set, the Spells sub-menu lists only this spell's cost variants, or one spell's
    /// slot ranks.</summary>
    private string? _spellFilter;

    /// <summary>Open the flyout on one sub-menu (null closes it). Opening one closes the other; the
    /// rows' pressed states mirror it without re-firing Toggled.</summary>
    private void SetFlyout(ActionMenuGroup? group, string? spellFilter = null)
    {
        _openGroup = group;
        _spellFilter = spellFilter;
        // Rebuilt rows never report their pointer leaving, so a stale cost preview clears here.
        SpendPreviewed?.Invoke(0);
        HideHover();
        foreach (var (key, button) in _groupButtons) button.SetPressedNoSignal(key == group);
        RefreshCaptionColors();
        // An open sub-menu reaches the bottom-centre slot; its hint and buttons step aside.
        Decision.Visible = group == null;
        if (group == null)
        {
            _flyout.Visible = false;
            _flyout.Clear();
            return;
        }
        RebuildFlyout();
        _flyout.Visible = true;
    }

    private void CloseFlyout() => SetFlyout(null);

    /// <summary>Rebuild the open sub-menu from the current entries, one flow per section.</summary>
    private void RebuildFlyout()
    {
        _flyout.Clear();
        if (_hover.Visible) PresentHover(null);
        if (_openGroup is not { } group) return;
        string? section = null;
        Godot.Container? flow = null;
        foreach (var entry in _entries.Where(e => e.Group == group
                     && (_spellFilter == null ? !e.RankRow : e.SpellBase == _spellFilter)))
        {
            if (flow == null || entry.Section != section)
            {
                if (entry.Section.Length > 0) _flyout.AddSection(entry.Section);
                flow = _flyout.AddFlow();
                section = entry.Section;
            }
            _flyout.AddChip(flow, entry.Chip with { KeyText = KeyFor(entry.Chip.Id) });
        }
    }
}
