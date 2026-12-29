using Godot;
using Ungilded.UI;

namespace Ungilded.Story;

/// <summary>The tip layer on the controller.</summary>
public partial class TutorialPopup
{
    private const string Group = "tutorial_popup";

    public override void _EnterTree() => AddToGroup(Group);

    /// <summary>True when a tip stops a click at <paramref name="point"/> (canvas pixels).</summary>
    public static bool Blocks(Node from, Vector2 point)
        => from.GetTree().GetFirstNodeInGroup(Group) is TutorialPopup popup && !popup.PassesClick(point);

    /// <summary>Cancel closes a step tip that a click would close.</summary>
    public override void _UnhandledInput(InputEvent e)
    {
        if (e is not InputEventJoypadButton || !e.IsActionPressed(InputNames.UiCancel) || _shown is not { Step: true, Request.ClickCloses: true }) return;
        CloseClicked();
        GetViewport().SetInputAsHandled();
    }
}
