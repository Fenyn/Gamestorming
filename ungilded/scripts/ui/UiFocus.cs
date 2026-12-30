using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

public static class UiFocus
{
    /// <summary>Deferred so the grab lands after the panel finishes showing.</summary>
    public static void Grab(Control? control)
    {
        if (control == null) return;
        Callable.From(() =>
        {
            if (GodotObject.IsInstanceValid(control) && control.IsVisibleInTree()) control.GrabFocus();
        }).CallDeferred();
    }

    /// <summary>A move of the mouse over a control focuses it, so one thing is lit whatever the player uses. A list that scrolls under a
    /// mouse at rest keeps its focus.</summary>
    public static void FollowMouse(Control control)
        => control.GuiInput += e => { if (e is InputEventMouseMotion && control.FocusMode == Control.FocusModeEnum.All && !control.HasFocus()) control.GrabFocus(); };

    public static void GrabFirst(IEnumerable<BaseButton> buttons) =>
        Grab(buttons.FirstOrDefault(b => !b.Disabled && b.Visible));
}
