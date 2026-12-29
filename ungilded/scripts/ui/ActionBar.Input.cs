using System;
using Godot;

namespace Ungilded.UI;

public partial class ActionBar
{
    /// <summary>Confirm, Move, Delay, End Turn and the player hotkeys, gated off while a modal is
    /// up. Esc closes an open sub-menu and is consumed here; otherwise it reaches GridInput3D's
    /// targeting cancel.</summary>
    public override void _UnhandledInput(InputEvent @event)
    {
        if (HandleCommandKey(@event)) GetViewport().SetInputAsHandled();
    }

    /// <summary>Run the command a key names. False when the key is not a command key, or when its
    /// entry is disabled (an action that cannot be taken, or a tutorial restriction). Spikes call it
    /// directly with an InputEventAction.</summary>
    public bool HandleCommandKey(InputEvent @event)
    {
        if (_hud?.ModalActive == true || !IsVisibleInTree())
            return false;

        if (_openGroup != null && @event.IsActionPressed(InputNames.UiCancel))
        {
            CloseFlyout();
            return true;
        }

        if (!_interactable) return false;

        if (@event.IsActionPressed(InputNames.ConfirmSet) && Decision.CanConfirmTargets)
            return Activate(Decision.ConfirmTargetsButton, () => ConfirmTargetsPressed?.Invoke());
        // Move also puts its own bands away, so it works while the menu is closed for them.
        if (@event.IsActionPressed(InputNames.Move))
            return Activate(_moveBtn, () => MovePressed?.Invoke());
        // Every other command comes from the open menu. While a tile or target is picked the menu
        // is closed, so a stray key (Space above all) cannot end the turn mid-pick.
        if (!MenuShown) return false;
        if (@event.IsActionPressed(InputNames.Delay))
            return Activate(_delayBtn, () => DelayPressed?.Invoke());
        if (@event.IsActionPressed(InputNames.Autobattle))
            return Activate(_autoBtn, () => AutobattlePressed?.Invoke());
        if (@event.IsActionPressed(InputNames.EndTurn))
            return Activate(_endBtn, () => EndTurnPressed?.Invoke());
        if (@event is not InputEventKey { Pressed: true, Echo: false } key
            || key.CtrlPressed || key.AltPressed || key.ShiftPressed || key.MetaPressed)
            return false;
        var code = Normalize(key.Keycode != Key.None ? key.Keycode : DisplayServer.KeyboardGetKeycodeFromPhysical(key.PhysicalKeycode));
        return TryBindUnderPointer(code) || TryFireHotkey(code);
    }

    private static bool Activate(Button button, Action fire)
    {
        if (button.Disabled || !button.Visible) return false;
        fire();
        return true;
    }
}
