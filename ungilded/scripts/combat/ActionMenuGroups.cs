using System.Collections.Generic;
using PF2e.Actions;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>The command menu's sub-menus. Strike, Move, Delay and End Turn sit on the menu itself.</summary>
public enum ActionMenuGroup { Spells, Abilities, Skills, Items }

/// <summary>Which sub-menu each skill, maneuver and feat action opens under. An action missing
/// from the table goes under Abilities when the character's class or feats grant it or it has the attack
/// trait, and under Skills otherwise.</summary>
internal static class ActionMenuGroups
{
    private static readonly Dictionary<string, ActionMenuGroup> Groups = new()
    {
        ["double-slice"] = ActionMenuGroup.Abilities, ["exacting-strike"] = ActionMenuGroup.Abilities,
        ["snagging-strike"] = ActionMenuGroup.Abilities, ["vicious-swing"] = ActionMenuGroup.Abilities,
        ["lunge"] = ActionMenuGroup.Abilities, ["sudden-charge"] = ActionMenuGroup.Abilities,
        ["shield-strike"] = ActionMenuGroup.Abilities, ["throw-weapon"] = ActionMenuGroup.Abilities,
        ["parting-shot"] = ActionMenuGroup.Abilities, ["revealing-stab"] = ActionMenuGroup.Abilities,
        ["combat-assessment"] = ActionMenuGroup.Abilities, ["trip"] = ActionMenuGroup.Abilities,
        ["disarm"] = ActionMenuGroup.Abilities, ["shove"] = ActionMenuGroup.Abilities,
        ["tumble-through"] = ActionMenuGroup.Abilities, ["feint"] = ActionMenuGroup.Abilities,
        ["point-blank-stance"] = ActionMenuGroup.Abilities, ["ricochet-stance"] = ActionMenuGroup.Abilities,

        ["parry"] = ActionMenuGroup.Abilities, ["twin-parry"] = ActionMenuGroup.Abilities,
        ["dueling-parry"] = ActionMenuGroup.Abilities, ["agile-shield-grip"] = ActionMenuGroup.Abilities,
        ["everstand-stance"] = ActionMenuGroup.Abilities, ["disarming-stance"] = ActionMenuGroup.Abilities,
        ["inspiring-marshal-stance"] = ActionMenuGroup.Abilities, ["devoted-guardian"] = ActionMenuGroup.Abilities,
        ["shielded-stride"] = ActionMenuGroup.Abilities, ["renewed-vigor"] = ActionMenuGroup.Abilities,
        ["stand"] = ActionMenuGroup.Abilities, ["escape"] = ActionMenuGroup.Abilities, ["cut-free"] = ActionMenuGroup.Abilities, ["strike-object"] = ActionMenuGroup.Abilities,
        ["hide"] = ActionMenuGroup.Abilities, ["end-take-cover"] = ActionMenuGroup.Abilities,

        ["quick-vial"] = ActionMenuGroup.Items, ["reload"] = ActionMenuGroup.Items,
        ["pick-up"] = ActionMenuGroup.Items, ["interact-wake"] = ActionMenuGroup.Items, ["interact-clean-off"] = ActionMenuGroup.Items,
        [ApplyAntiparalysisSalveAction.Id] = ActionMenuGroup.Items,
        ["release-weapon"] = ActionMenuGroup.Items,
        ["ignite-light"] = ActionMenuGroup.Items, ["douse-light"] = ActionMenuGroup.Items, ["drop-light"] = ActionMenuGroup.Items, ["pick-up-light"] = ActionMenuGroup.Items,
        ["release-shield-grip"] = ActionMenuGroup.Items, ["pick-up-released-weapon"] = ActionMenuGroup.Items,
        ["remove-lodged-weapon"] = ActionMenuGroup.Items, ["draw-carried-item"] = ActionMenuGroup.Items,
        ["stow-held-item"] = ActionMenuGroup.Items, ["steal"] = ActionMenuGroup.Items,

        ["demoralize"] = ActionMenuGroup.Abilities,

        ["reach-spell"] = ActionMenuGroup.Spells,
        ["drain-bonded-item"] = ActionMenuGroup.Spells, ["drain-familiar"] = ActionMenuGroup.Spells,
    };

    /// <summary>Actions that also get a row on the menu itself while they are listed, because the
    /// turn usually starts with them (standing up from prone, breaking a grab, cutting a strand, striking a hiding place, picking up a weapon, shaking a sleeping
    /// ally awake, cleaning off filth that slows).</summary>
    private static readonly HashSet<string> Pinned = new() { "stand", "escape", "cut-free", "strike-object", "pick-up", "interact-wake", "interact-clean-off" };

    internal static ActionMenuGroup For(string id, BaseAction action, bool owned = false)
        => Groups.TryGetValue(id, out var group) ? group
            : owned || action.Traits?.HasTraitById(TraitIds.Attack) == true ? ActionMenuGroup.Abilities : ActionMenuGroup.Skills;

    internal static bool IsPinned(string id) => Pinned.Contains(id);
}
