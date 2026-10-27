using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>The menu parts a tutorial tip can point at.</summary>
public partial class ActionBar
{
    /// <summary>The drawn parts that belong to the entry whose label starts with
    /// <paramref name="label"/> ("Strike" also finds "Strike -5"): a menu row and its open sub-menu,
    /// or for a sub-menu entry ("Recall Knowledge") its pinned row, or the row of its sub-menu and
    /// that sub-menu once it is open.</summary>
    public IEnumerable<Control> CommandParts(string label)
    {
        bool found = false;
        foreach (var button in _captions)
        {
            if (!button.ActionText.StartsWith(label, StringComparison.OrdinalIgnoreCase) || !button.IsVisibleInTree()) continue;
            found = true;
            yield return button;
            if (_openGroup is { } open && _groupButtons[open] == button && _flyout.IsVisibleInTree()) yield return _flyout;
        }
        if (found) yield break;

        var entry = _entries.FirstOrDefault(e => e.Chip.Name.StartsWith(label, StringComparison.OrdinalIgnoreCase));
        if (entry == null) yield break;
        if (entry.Pinned && _pinned.IsVisibleInTree())
        {
            yield return _pinned;
            yield break;
        }
        var row = _groupButtons[entry.Group];
        if (row.IsVisibleInTree()) yield return row;
        if (_openGroup == entry.Group && _flyout.IsVisibleInTree()) yield return _flyout;
    }
}
