using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Data;

public static partial class ActionDetails
{
    private const string ChannelRequirement = "A channel that heals living creatures and harms undead, or harms living creatures and heals undead.";
    private static ActionDetail ApplyOptionRules(string option, ActionDetail card, bool preserveDescription)
    {
        var fields = card.Fields.ToList();
        var traits = card.Traits;
        void Set(string label, string value)
        {
            fields.RemoveAll(f => f.Label == label);
            fields.Add(Field(label, value));
        }
        switch (option)
        {
            case "command-undead":
                fields.RemoveAll(field => field.Label is "Damage" or "Healing" or "1 action" or "2 actions" or "3 actions");
                card = card with { ActionCost = null, RulesText = "", Description = "Replace a single-target Harm's effects with an attempt to command one undead creature. The spell's normal actions and slot cost still apply." };
                Set("Actions", "1 or 2, as for single-target Harm");
                Set("Targets", "One undead creature at least 3 levels below you");
                Set("Defense", "Will save; an existing controller also saves and uses the better result.");
                Set("Failure", "Controlled minion for 1 minute; 1 hour on a critical failure.");
                Set("Critical success", "Unaffected and immune to Command Undead for 24 hours.");
                break;
            case "versatile-font":
                Set("Divine font", "Prepare Heal and Harm within the same daily font slot total, at your highest spell rank.");
                break;
            case "precise-finisher": Set("Failure", "Full precision damage"); break;
            case "combination-finisher": Set("Multiple attack penalty", "-4 / -8; -3 / -6 with an agile weapon"); break;
            case "intimidating-glare":
                traits = traits.Where(t => t is not ("Auditory" or "Linguistic")).Append("Visual")
                    .Distinct(StringComparer.OrdinalIgnoreCase).ToArray();
                Set("Language", "No shared-language penalty"); break;
            case "intimidating-prowess": Set("Language", "No shared-language penalty"); break;
            case "raging-intimidation": Set("Requirements", "You can Demoralize while raging."); break;
            case "dual-thrower":
                Set("Range", "Range of both qualifying weapons"); break;
            case "shield-warden-fighter": Set("Targets", "An adjacent ally taking physical damage from an attack"); break;
            case "communal-healing": Set("Additional healing", "You regain HP equal to the spell's rank when it heals an ally."); break;
            case "quick-shield-block": Set("Reactions", "One extra Shield Block reaction each turn"); break;
            case "reflexive-shield":
                Set("Reflex saves", "Your raised shield's circumstance AC bonus also applies.");
                Set("Shield Block", "You can block damage you take from a Reflex save, regardless of damage type."); break;
            case "eidolons-opportunity": Set("Actor", "Your eidolon"); break;
            case "directed-channel":
                Set("Channel mode", "Choose a 30 ft emanation or an aimed 60 ft cone.");
                break;
            case "cast-down":
                Set("Spellshape", "Spend 1 action immediately before a single-target cast.");
                Set("Damaged target", "Falls prone; a critical failure also gives -10 ft status Speed for 1 minute.");
                break;
            case "selective-energy":
                Set("Excluded targets", "Choose up to 5 creatures in the area.");
                break;
            case "divine-infusion":
                Set("Spellshape", "Spend 1 action immediately before healing one creature.");
                Set("Additional melee damage", "1d6 vitality with Heal or void with Harm; 2d6 at rank 5 and 3d6 at rank 8.");
                Set("Infusion duration", "Until the end of the healed creature's next turn.");
                break;
            case "channel-smite":
                if (card.Name is "Heal" or "Harm")
                {
                    fields.RemoveAll(field => field.Label is "1 action" or "2 actions" or "3 actions" or "Defense");
                    traits = traits.Where(trait => !trait.Equals("Manipulate", StringComparison.OrdinalIgnoreCase)).ToArray();
                    Set("Casting", "One-action damage form, included in Channel Smite.");
                    Set("Defense", "Automatic failure on a Strike hit; critical failure on a critical hit.");
                    Set("Spell cost", "Spent even if the Strike misses or the energy cannot damage the target.");
                }
                break;
            case "raise-symbol":
                Set("Religious symbol", "If the shield is a religious symbol, raising it also grants Raise Symbol.");
                break;
            case "restorative-strike":
                if (card.Name == "Strike")
                {
                    Set("Range", "Melee reach");
                    Set("Favored weapon", "+1 status to this attack.");
                }
                else
                {
                    fields.RemoveAll(field => field.Label is "1 action" or "2 actions" or "3 actions" or "Defense" or "Damage");
                    traits = traits.Where(trait => !trait.Equals("Manipulate", StringComparison.OrdinalIgnoreCase)).ToArray();
                    card = card with { ActionCost = 1, RulesText = "",
                        Description = "Use the one-action form to heal yourself. On a Strike hit, a second compatible willing creature adjacent to the struck enemy can receive the same spell roll." };
                    Set("Casting", "Included in Restorative Strike; one spell slot total.");
                    Set("Healing", "One spell roll, shared by both recipients.");
                }
                break;
            case "divine-weapon":
                Set("Trigger", "Finish casting from a divine spell slot on your turn; once per turn.");
                if (card.Name == "Strike")
                {
                    Set("Additional damage", "1d4 spirit; 2d4 against the opposing holy or unholy trait.");
                    Set("Duration", "All Strikes with the chosen weapon until your turn ends.");
                }
                break;
            case "divine-rebuttal":
                Set("Weapon", "Your deity's favored weapon");
                Set("Range", "Adjacent creature using the triggering magical ability");
                Set("Sanctification", "The Strike gains your holy or unholy trait.");
                Set("Allied save bonus", "+2 circumstance on a hit; +3 on a critical hit, against the triggering effect.");
                break;
            case "prayer-touched-weapon":
                Set("Additional damage", "1d6 vitality; harms undead and creatures with void healing.");
                Set("Duration", "All Strikes with the chosen weapon until your turn ends.");
                break;
            case "detonating-spell":
                Set("Targets", "One creature; the spell must deal damage to it.");
                Set("Splash", "Damage equal to the spell's rank to adjacent creatures, excluding the original target.");
                Set("Damage type", "A type the spell dealt to its target.");
                break;
            case "turn-undead":
                // Preset Heal/Harm lack the dual-effect channel data required by these hooks.
                Set("Channel mode", "This spell has no channel that affects both living creatures and undead.");
                break;
        }
        // Spell descriptions explain the effect; variant values and feat changes stay in fields.
        // Other action prose can contradict modifiers such as Precise Finisher's failure damage.
        return card with { Description = preserveDescription ? card.Description : "", Fields = fields, Traits = traits };
    }
}
