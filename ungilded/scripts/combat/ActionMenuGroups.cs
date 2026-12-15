using System.Collections.Generic;
using PF2e.Actions;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>The command menu's sub-menus. Strike, Move, Delay and End Turn sit on the menu itself.</summary>
public enum ActionMenuGroup { Attack, Defend, Skills, Items, Spells }

/// <summary>Which sub-menu each skill, maneuver and feat action opens under. An action missing
/// from the table goes under Attack when it has the attack trait, and under Skills otherwise.</summary>
internal static class ActionMenuGroups
{
    private static readonly Dictionary<string, ActionMenuGroup> Groups = new()
    {
        ["double-slice"] = ActionMenuGroup.Attack, ["exacting-strike"] = ActionMenuGroup.Attack,
        ["snagging-strike"] = ActionMenuGroup.Attack, ["vicious-swing"] = ActionMenuGroup.Attack,
        ["lunge"] = ActionMenuGroup.Attack, ["sudden-charge"] = ActionMenuGroup.Attack,
        ["shield-strike"] = ActionMenuGroup.Attack, ["throw-weapon"] = ActionMenuGroup.Attack,
        ["parting-shot"] = ActionMenuGroup.Attack, ["revealing-stab"] = ActionMenuGroup.Attack,
        ["combat-assessment"] = ActionMenuGroup.Attack, ["trip"] = ActionMenuGroup.Attack,
        ["disarm"] = ActionMenuGroup.Attack, ["shove"] = ActionMenuGroup.Attack,
        ["tumble-through"] = ActionMenuGroup.Attack, ["feint"] = ActionMenuGroup.Attack,
        ["point-blank-stance"] = ActionMenuGroup.Attack, ["ricochet-stance"] = ActionMenuGroup.Attack,

        ["parry"] = ActionMenuGroup.Defend, ["twin-parry"] = ActionMenuGroup.Defend,
        ["dueling-parry"] = ActionMenuGroup.Defend, ["agile-shield-grip"] = ActionMenuGroup.Defend,
        ["everstand-stance"] = ActionMenuGroup.Defend, ["disarming-stance"] = ActionMenuGroup.Defend,
        ["inspiring-marshal-stance"] = ActionMenuGroup.Defend, ["devoted-guardian"] = ActionMenuGroup.Defend,
        ["shielded-stride"] = ActionMenuGroup.Defend, ["renewed-vigor"] = ActionMenuGroup.Defend,
        ["stand"] = ActionMenuGroup.Defend, ["escape"] = ActionMenuGroup.Defend,
        ["hide"] = ActionMenuGroup.Defend, ["end-take-cover"] = ActionMenuGroup.Defend,

        ["quick-vial"] = ActionMenuGroup.Items, ["reload"] = ActionMenuGroup.Items,
        ["pick-up"] = ActionMenuGroup.Items, ["interact-wake"] = ActionMenuGroup.Items, ["release-weapon"] = ActionMenuGroup.Items,
        ["release-shield-grip"] = ActionMenuGroup.Items, ["pick-up-released-weapon"] = ActionMenuGroup.Items,
        ["remove-lodged-weapon"] = ActionMenuGroup.Items, ["draw-carried-item"] = ActionMenuGroup.Items,
        ["stow-held-item"] = ActionMenuGroup.Items, ["steal"] = ActionMenuGroup.Items,

        ["reach-spell"] = ActionMenuGroup.Spells,
        ["drain-bonded-item"] = ActionMenuGroup.Spells, ["drain-familiar"] = ActionMenuGroup.Spells,
    };

    /// <summary>Actions that also get a row on the menu itself while they are listed, because the
    /// turn usually starts with them (standing up from prone, breaking a grab, picking up a weapon, shaking a sleeping
    /// ally awake).</summary>
    private static readonly HashSet<string> Pinned = new() { "stand", "escape", "pick-up", "interact-wake" };

    internal static ActionMenuGroup For(string id, BaseAction action)
        => Groups.TryGetValue(id, out var group) ? group
            : action.Traits?.HasTraitById(TraitIds.Attack) == true ? ActionMenuGroup.Attack : ActionMenuGroup.Skills;

    internal static bool IsPinned(string id) => Pinned.Contains(id);
}
