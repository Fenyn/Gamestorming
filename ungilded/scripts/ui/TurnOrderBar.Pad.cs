using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Devices;

namespace Ungilded.UI;

/// <summary>Picking the Delay slot with the controller: the tiles on offer take focus.</summary>
public partial class TurnOrderBar
{
    /// <summary>The tiles in turn order, each with its combatant's id.</summary>
    public IEnumerable<(int Id, Control Tile)> Tiles
        => RowsInTurnOrder().Where(row => row.HasMeta(IdMeta)).Select(row => (row.GetMeta(IdMeta).AsInt32(), row));

    /// <summary>Do what a click on the combatant's tile does.</summary>
    public void Pick(int id) => UnitPressed?.Invoke(id);

    private void WirePick(Control chip)
    {
        Settings.KeyBindings.Watch(chip, () => chip.FocusMode = InputDevice.PadActive ? FocusModeEnum.All : FocusModeEnum.None);
        chip.FocusEntered += chip.QueueRedraw;
        chip.FocusExited += chip.QueueRedraw;
        chip.Draw += () =>
        {
            if (chip.HasFocus()) chip.DrawStyleBox(GetThemeStylebox("focus", "Button"), new Rect2(Vector2.Zero, chip.Size));
        };
    }

    public override void _Process(double delta)
    {
        if (!InputDevice.PadActive || GetViewport().GuiGetFocusOwner() != null || Autoload.ModalStack.Instance?.IsOpen == true) return;
        RowsInTurnOrder().FirstOrDefault(row => row.FocusMode == FocusModeEnum.All && row.IsVisibleInTree())?.GrabFocus();
    }
}
