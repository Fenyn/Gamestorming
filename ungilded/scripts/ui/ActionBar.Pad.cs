using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Devices;
using Ungilded.Story;

namespace Ungilded.UI;

/// <summary>
/// The menu on the controller: a lit row, moved with the D-pad or the stick. The rows take focus only
/// while the controller is in use, so no key can press a row the mouse left lit.
/// </summary>
public partial class ActionBar
{
    /// <summary>True while the controller's cursor is out on the board and the menu gives up focus.</summary>
    public Func<bool>? CursorOut { get; set; }

    /// <summary>The menu row lit last, which gets the focus back after a sub-menu or an action.</summary>
    private Button? _padRow;

    /// <summary>The sub-menu entry lit last, for when its rows are rebuilt.</summary>
    private string _padEntry = "";

    /// <summary>A sub-menu has opened and the focus has yet to move into it.</summary>
    private bool _padEnters;

    private void WirePad()
    {
        foreach (var caption in _captions)
        {
            caption.AddThemeStyleboxOverride("focus", caption.GetThemeStylebox("hover"));
            Settings.KeyBindings.Watch(caption, () => caption.FocusMode = InputDevice.PadActive ? FocusModeEnum.All : FocusModeEnum.None);
        }
        InputDevice.Watch(this, TakePointerRow);
    }

    /// <summary>The row or the entry the pointer was on keeps its light.</summary>
    private void TakePointerRow()
    {
        for (Node? n = InputDevice.Hovered; n is Control control && control != this; n = n.GetParent())
            if (control is Button { FocusMode: FocusModeEnum.All } row && IsAncestorOf(row))
            {
                row.GrabFocus();
                _padEnters = false;
                return;
            }
        _padEnters = _openGroup != null;
    }

    private void PadStep()
    {
        if (!InputDevice.PadActive) return;
        var owner = GetViewport().GuiGetFocusOwner();
        bool inside = owner != null && IsAncestorOf(owner);
        if (!MenuShown || !IsVisibleInTree() || !_interactable || Blocked || CursorOut?.Invoke() == true
            || Autoload.ModalStack.Instance?.IsOpen == true)
        {
            if (inside) owner!.ReleaseFocus();
            return;
        }
        // A screen over the fight, such as the pause menu or the bug form, keeps its own focus.
        if (owner != null && !inside && _hud?.IsAncestorOf(owner) != true) return;

        var entries = _openGroup == null ? new List<(Button Chip, ChipSpec Spec)>() : _flyout.Chips.ToList();
        if (entries.Count > 0 && (_padEnters || !inside))
        {
            var chosen = _padEnters ? null : entries.FirstOrDefault(c => c.Spec.Id == _padEntry).Chip;
            (chosen ?? entries.FirstOrDefault(c => c.Spec.Enabled).Chip ?? entries[0].Chip).GrabFocus();
            _padEnters = false;
            return;
        }
        if (inside)
        {
            if (_flyout.IsAncestorOf(owner!)) _padEntry = _hoveredChip?.Id ?? _padEntry;
            else
            {
                _padRow = owner as Button;
                if (_openGroup != null) CloseFlyout();
            }
            return;
        }
        FirstRow()?.GrabFocus();
    }

    /// <summary>The row lit last while it works, else the first action that does. The rows that give the
    /// turn away are never picked for the player.</summary>
    private Button? FirstRow()
    {
        if (_padRow is { } last && IsInstanceValid(last) && last.IsVisibleInTree() && !last.Disabled) return last;
        var rows = _pinned.IsVisibleInTree() ? _pinned.Chips.Select(c => c.Chip).ToList() : new List<Button>();
        rows.AddRange(_captions.Where(c => c != _delayBtn && c != _autoBtn && c != _endBtn).OrderBy(c => c.GetGlobalRect().Position.Y));
        return rows.FirstOrDefault(row => !row.Disabled && row.IsVisibleInTree()) ?? _moveBtn;
    }

    /// <summary>A tutorial that dims the screen stops the mouse outside its opening, so it stops the lit
    /// row there too.</summary>
    public override void _Input(InputEvent e)
    {
        if (e is not InputEventJoypadButton || !e.IsActionPressed(InputNames.UiAccept)) return;
        if (GetViewport().GuiGetFocusOwner() is { } row && IsAncestorOf(row) && TutorialPopup.Blocks(this, row.GetGlobalRect().GetCenter()))
            GetViewport().SetInputAsHandled();
    }
}
