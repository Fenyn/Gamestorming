using System.Collections.Generic;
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
        _padEnters = group != null;
        // Rebuilt rows never report their pointer leaving, so a stale cost preview clears here.
        PreviewAbility(0);
        HideHover();
        foreach (var (key, button) in _groupButtons) button.SetPressedNoSignal(key == group);
        RefreshCaptionColors();
        // An open sub-menu reaches the bottom-centre slot; its hint and buttons step aside.
        Decision.Visible = group == null;
        if (KeyHints != null) KeyHints.Hints.Visible = group == null;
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
        if (_spellFilter == null)
        {
            ShowGroup(group);
            return;
        }
        var lists = _entries.Where(e => e.Group == group && !e.Fold && (e.SpellBase == _spellFilter || e.SpellId == _spellFilter))
            .GroupBy(e => e.Section)
            .Select(g => (g.Key, (IReadOnlyList<ChipSpec>)g.Select(e => Keyed(e) with { Name = ShortName(e.Chip.Name, g.Key) }).ToList())).ToList();
        _flyout.AddSheet(lists, FlyoutRoom);
    }

    /// <summary>"Force Barrage (1 action)" under the heading "Force Barrage" reads "1 action".</summary>
    private static string ShortName(string name, string heading)
        => name.StartsWith(heading + " (") && name.EndsWith(')') ? name[(heading.Length + 2)..^1] : name;

    /// <summary>Cells across the spell table.</summary>
    [Godot.Export] public int SpellColumns { get; set; } = 4;

    /// <summary>Entries a sub-menu with no headings stacks before it takes a second column.</summary>
    [Godot.Export] public int PlainSheetRows { get; set; } = 6;

    private ChipSpec Keyed(MenuEntry entry) => entry.Chip with { KeyText = KeyFor(entry.Chip.Id) };

    /// <summary>The whole sub-menu: spells in rows by rank, highest first; abilities in columns under
    /// the class name and Maneuvers; the rest in two columns.</summary>
    private void ShowGroup(ActionMenuGroup group)
    {
        var sections = _entries.Where(e => e.Group == group && !e.Nested).GroupBy(e => e.Section)
            .Select(g => (Label: g.Key, Specs: (IReadOnlyList<ChipSpec>)g.Select(Keyed).ToList())).ToList();
        if (sections.Count == 0) return;
        if (group == ActionMenuGroup.Spells)
        {
            var rows = sections.OrderBy(s => SpellRowOrder(s.Label)).ToList();
            int columns = System.Math.Min(SpellColumns, rows.Max(r => r.Specs.Count));
            _flyout.AddTable(rows.Select(r => (r.Label + SlotsLeft(r.Label), r.Specs)).ToList(), columns, FlyoutRoom);
            return;
        }
        if (group == ActionMenuGroup.Abilities)
        {
            _flyout.AddSheet(sections, FlyoutRoom);
            return;
        }
        int most = sections.Max(s => s.Specs.Count);
        _flyout.AddSheet(sections, FlyoutRoom, System.Math.Max(PlainSheetRows, (most + 1) / 2));
    }

    /// <summary>Pixels from the menu's right side to the right margin.</summary>
    private float FlyoutRoom => GetGlobalRect().End.X - RightMargin - HoverGap - _bar.GetGlobalRect().End.X;

    private static int SpellRowOrder(string section) => section switch
    {
        CantripSection => -100,
        StaffSection => -99,
        FontSection => -98,
        _ => -int.Parse(section["Rank ".Length..]),
    };

    /// <summary>" x3" after a spontaneous caster's rank: the slots of that rank left.</summary>
    private string SlotsLeft(string section)
    {
        var slots = _state.SpellEntries.SelectMany(s => s.SlotRanks).ToList();
        if (slots.Count == 0 || !section.StartsWith("Rank ")) return "";
        return $" x{slots.FirstOrDefault(r => RankSection(r.SlotRank) == section)?.SlotsLeft ?? 0}";
    }
}
