using Godot;

namespace Ungilded.UI;

/// <summary>
/// String consts for every input action the HUD reads, plus the keycap lookup that turns an action
/// into the key the player presses. UI code reads actions only (never raw keycodes) and writes no
/// literal action names, so a rebind reaches every caption and the help overlay at once.
/// </summary>
public static class InputNames
{
    public const string Move = "combat_move";
    public const string EndTurn = "combat_end_turn";
    public const string Delay = "combat_delay";
    /// <summary>Leave the acting hero to the AI, and take it back.</summary>
    public const string Autobattle = "combat_autobattle";
    public const string Confirm = "combat_confirm";
    public const string Decline = "combat_decline";
    /// <summary>Confirm a set of chosen targets or squares. On the controller the confirm button
    /// chooses each one, so the set has its own.</summary>
    public const string ConfirmSet = "combat_confirm_set";
    /// <summary>Controller only: move the cursor over the board while the command menu waits.</summary>
    public const string Look = "combat_look";
    /// <summary>Controller only: put the cursor on the next target.</summary>
    public const string NextTarget = "combat_next_target";
    public const string Help = "combat_help";
    public const string LogToggle = "combat_log_toggle";
    public const string Journal = "combat_journal";
    /// <summary>While aiming: hold to open every ledger of the forecast at once.</summary>
    public const string ForecastDetails = "forecast_details";
    /// <summary>While moving: raise or lower the layer the move ends at (fly higher, land, burrow).</summary>
    public const string LayerUp = "combat_layer_up";
    public const string LayerDown = "combat_layer_down";
    /// <summary>Choose the other creature of a square two share.</summary>
    public const string SwitchCreature = "combat_switch_creature";
    /// <summary>Re-centre the combat camera on the active unit.</summary>
    public const string Focus = "combat_focus";
    /// <summary>Look at the whole board from above, and go back.</summary>
    public const string Overview = "camera_overview";

    /// <summary>Turn the camera a quarter turn around the pivot.</summary>
    public const string RotateLeft = "camera_rotate_left";
    public const string RotateRight = "camera_rotate_right";

    /// <summary>Controller only: hold to bring the camera closer or take it back. The mouse has the wheel.</summary>
    public const string ZoomIn = "camera_zoom_in";
    public const string ZoomOut = "camera_zoom_out";

    /// <summary>Paged screens: Q and E page back and forth.</summary>
    public const string MenuPrev = "menu_prev";
    public const string MenuNext = "menu_next";

    /// <summary>Freeplay setup: turn to a party member.</summary>
    public const string MenuTab1 = "menu_tab_1";
    public const string MenuTab2 = "menu_tab_2";
    public const string MenuTab3 = "menu_tab_3";
    public const string MenuTab4 = "menu_tab_4";
    public const string SetupSuggest = "setup_suggest";
    public const string SetupConfirm = "setup_confirm";
    public const string SetupDepart = "setup_depart";
    public const string SetupBlueprints = "setup_blueprints";
    public const string SetupBestiary = "setup_bestiary";
    public const string SetupAchievements = "setup_achievements";
    public const string SetupTitle = "setup_title";

    /// <summary>Controller only: the hero before or after, on the triggers.</summary>
    public const string HeroPrev = "menu_hero_prev";
    public const string HeroNext = "menu_hero_next";

    /// <summary>Open the party menu, and the pause menu where there is none.</summary>
    public const string PartyMenu = "party_menu";
    public const string PauseMenu = "pause_menu";

    /// <summary>Party menu: hand the lit item to another hero.</summary>
    public const string MenuGive = "menu_give";

    /// <summary>Field screens: walk the party, camera-relative on the ground plane.</summary>
    public const string WalkLeft = "walk_left";
    public const string WalkRight = "walk_right";
    public const string WalkUp = "walk_up";
    public const string WalkDown = "walk_down";

    /// <summary>Field screens: hold to walk at run speed.</summary>
    public const string Run = "run";

    /// <summary>Field screens: examine the spot the leader stands in.</summary>
    public const string Interact = "interact";

    /// <summary>Field screens: open or close the map of the lower ward.</summary>
    public const string Map = "field_map";

    /// <summary>Homestead: use the held item on the square in front.</summary>
    public const string FarmUse = "farm_use";

    /// <summary>Homestead: take the slot before or after in hand, and show the next row of the backpack.</summary>
    public const string FarmSlotPrev = "farm_slot_prev";
    public const string FarmSlotNext = "farm_slot_next";
    public const string FarmRow = "farm_row";

    /// <summary>Homestead, on the gamepad: open and close the backpack, and lift or drop an item in it.</summary>
    public const string FarmPack = "farm_pack";
    public const string FarmPackMove = "farm_pack_move";

    /// <summary>Homestead: open the list of things to put on the farm, and turn or pick up one of them. In the backpack the second eats.</summary>
    public const string FarmBuild = "farm_build";
    public const string FarmTurn = "farm_turn";

    /// <summary>Homestead: take a slot of the toolbar in hand, first to last.</summary>
    public static readonly System.Collections.Generic.List<StringName> FarmSlots = new()
    {
        "farm_slot_1", "farm_slot_2", "farm_slot_3", "farm_slot_4", "farm_slot_5", "farm_slot_6",
        "farm_slot_7", "farm_slot_8", "farm_slot_9", "farm_slot_10", "farm_slot_11", "farm_slot_12",
    };

    /// <summary>Debug builds: open or close the dev jump menu.</summary>
    public const string DevJump = "dev_jump_menu";

    /// <summary>Godot's built-in cancel action. Listed here so no script carries the literal.</summary>
    public const string UiCancel = "ui_cancel";

    /// <summary>Godot's built-in accept action.</summary>
    public const string UiAccept = "ui_accept";

    /// <summary>Godot's built-in list navigation, read by the menu screens.</summary>
    public const string UiUp = "ui_up";
    public const string UiDown = "ui_down";
    public const string UiLeft = "ui_left";
    public const string UiRight = "ui_right";
    public const string UiFocusNext = "ui_focus_next";
    public const string UiFocusPrev = "ui_focus_prev";

    /// <summary>
    /// Display name of the first key bound to <paramref name="action"/> ("1", "Q", "Space").
    /// Falls back to the given text when the action has no key event, so an unbound action reads
    /// as itself instead of as an empty keycap. With the controller in use it is the picture of the
    /// action's button, or empty when the action has none.
    /// </summary>
    public static string KeyLabelFor(StringName action)
    {
        return Devices.InputDevice.PadActive ? Devices.PadGlyphs.Label(action) : KeyName(action);
    }

    /// <summary>As <see cref="KeyLabelFor"/>, but the key whichever device is in use.</summary>
    public static string KeyName(StringName action)
    {
        if (!InputMap.HasAction(action)) return action.ToString();

        foreach (var evt in InputMap.ActionGetEvents(action))
        {
            if (evt is not InputEventKey key) continue;

            Key code = key.Keycode != Key.None
                ? key.Keycode
                : DisplayServer.KeyboardGetKeycodeFromPhysical(key.PhysicalKeycode);
            if (code == Key.Escape) return "Esc";
            if (code != Key.None) return OS.GetKeycodeString(code);
        }
        return action.ToString();
    }
}
