using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Data;
using PF2e.RuleEvents;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Rules;

namespace Ungilded.Data;

public static partial class ActionDetails
{
    /// <summary>Feature rules come from this host; pack traits do not replace the implemented rules.</summary>
    public static IReadOnlyList<ActionDetail> ForOption(FreeplayOption option)
    {
        var feature = option.Factory();
        string slug = PackSlug(option.Id);
        var featTraits = FeatLookup.Find(slug)?.Traits.Select(Title).ToArray() ?? [];
        var cards = new List<ActionDetail>();
        var actions = feature.GrantedActions.Select(a => ForAction(a)).ToList();
        if (option.Id == "bastion-dedication") actions.Add(ReactiveShield());
        if (option.Id == "dual-weapon-warrior-dedication") actions.Add(ForAction(new DoubleSliceAction()));
        if (ReactionRules.TryGetValue(option.Id, out var reaction))
        {
            cards.Add(new ActionDetail { Id = option.Id, Name = feature.DisplayName,
                Use = reaction.Use, Traits = featTraits, Fields = reaction.Fields });
        }
        else if (actions.Count == 1 && actions[0].Name == feature.DisplayName)
        {
            cards.Add(actions[0] with { Id = option.Id, Description = feature.Description,
                Traits = featTraits.Concat(actions[0].Traits).Distinct(StringComparer.OrdinalIgnoreCase).ToArray() });
            actions.Clear();
        }
        else
        {
            cards.Add(new ActionDetail { Id = option.Id, Name = feature.DisplayName,
                Description = option.Id == "eidolons-retort" ? "Your eidolon gains Reactive Strike." : feature.Description,
                Use = ActionUseKind.Passive, Traits = featTraits,
                Fields = option.Id is "directed-channel" or "selective-energy" or "turn-undead"
                    ? Rows("Requirements", option.Id is "directed-channel" or "selective-energy" ? "An area Heal or Harm." : ChannelRequirement) : [] });
        }
        cards.AddRange(actions.Select(a => WithRelationship(a, "Granted action")));
        var domain = feature switch
        {
            PF2e.RuleEvents.Features.DomainInitiateFeature initiate => initiate.Domain,
            _ => null,
        };
        if (domain?.InitialSpell is { } focus)
            cards.AddRange(ForSpellVariants(focus).Select(card => WithRelationship(card, "Granted focus spell")));
        if (option.Id == "sacred-ground")
            cards[0] = cards[0] with { Use = ActionUseKind.Action, ActionCost = null,
                Fields = Rows("Prayer", "1 minute", "Area", "30 ft burst centered on the prayer's location", "Duration", "10 minutes",
                    "Healing", "Your level in HP after 10 minutes of continuous presence", "Frequency", "Once per 10 minutes") };
        if (RelatedActions.TryGetValue(option.Id, out var related))
            foreach (string id in related)
            {
                var card = option.Id == "healing-hands" && id == "heal"
                    ? ForSpell(PresetSpells.Get(PresetSpells.HealId)!, healingDieSize: 10) : RelatedAction(id);
                if (card != null && cards.All(c => c.Id != card.Id))
                {
                    bool channel = option.Id is "directed-channel" or "selective-energy" or "turn-undead";
                    card = ApplyOptionRules(option.Id, card, preserveDescription: id is "heal" or "harm");
                    cards.Add(WithRelationship(card, channel ? "Related action"
                        : option.Id == "eidolons-retort" ? "Granted action" : "Modified action"));
                }
            }
        return cards;
    }

    private static ActionDetail WithRelationship(ActionDetail detail, string relationship) => detail with
        { IsGranted = relationship.StartsWith("Granted", StringComparison.Ordinal),
            Fields = new[] { Field("Relation", relationship) }.Concat(detail.Fields).ToArray() };

    private static ActionDetail? RelatedAction(string id)
    {
        if (id == "heal") return ForSpell(PresetSpells.Get(PresetSpells.HealId)!);
        if (id == "harm") return ForSpell(PresetSpells.Get(PresetSpells.HarmId)!);
        if (id == "feint") return ForAction(new FeintAction { ActionName = "Feint", ActionCostCount = 1,
            RequiresTarget = true, TargetMode = TargetMode.Enemies });
        if (id == "raise-a-shield") return ForAction(new RaiseShieldAction());
        if (id == "cast-a-spell") return new() { Id = id, Name = "Cast a Spell", Use = ActionUseKind.Action,
            Fields = Rows("Actions", "Varies by spell", "Range", "Varies by spell") };
        if (id == "shield-block") return new() { Id = id, Name = "Shield Block", Use = ActionUseKind.Reaction,
            Fields = Rows("Trigger", "A physical attack would damage you.", "Requirements", "Your shield is raised.",
                "Effect", "Reduce the damage by your shield's Hardness. You and the shield take the remaining damage.") };
        if (id == "strike") return new() { Id = id, Name = "Strike", Use = ActionUseKind.Action, ActionCost = 1,
            Traits = ["Attack"], Fields = Rows("Range", "Weapon reach or range", "Defense", "Attack vs AC", "Damage", "Weapon damage") };
        if (id == "stride") return new() { Id = id, Name = "Stride", Use = ActionUseKind.Action, ActionCost = 1,
            Traits = ["Move"], Fields = Rows("Movement", "Up to your Speed") };
        if (id == "reactive-strike") return new() { Id = id, Name = "Reactive Strike", Use = ActionUseKind.Reaction,
            Fields = ReactionRules["reactive-strike"].Fields };
        var spec = ClassActions.All.FirstOrDefault(a => a.Id == id);
        if (spec != null) return ForAction(new ClassAction(spec));
        var definition = SkillActionCatalog.Get(id);
        return definition == null ? null : ForAction(definition.CreateAction());
    }

    private static string PackSlug(string id) => id switch
    {
        _ when id.StartsWith("expanded-domain-initiate-", StringComparison.Ordinal) => "expanded-domain-initiate",
        _ when id.StartsWith("domain-initiate-", StringComparison.Ordinal) => "domain-initiate",
        "steady-spellcasting-flick" or "steady-spellcasting-tharr" => "steady-spellcasting",
        "widen-spell-fenwick" or "widen-spell-flick" => "widen-spell",
        "quickened-casting-fenwick" or "quickened-casting-flick" => "quickened-casting",
        "second-wind-barbarian" => "second-wind", "quick-tempered-barbarian" => "quick-tempered",
        "furious-footfalls-barbarian" => "furious-footfalls", "reactive-strike-barbarian" => "reactive-strike",
        "shield-warden-fighter" => "shield-warden", _ => id,
    };

    private sealed record FeatureUse(ActionUseKind Use, ActionDetailField[] Fields);
    private static FeatureUse Reaction(params string[] pairs) => new(ActionUseKind.Reaction, Rows(pairs));
    private static readonly IReadOnlyDictionary<string, FeatureUse> ReactionRules = new Dictionary<string, FeatureUse>
    {
        ["divine-rebuttal"] = Reaction("Trigger", "An ally is about to save against a magical ability from an adjacent creature.",
            "Requirements", "Wield your deity's favored weapon.", "Effect", "Strike that creature with the favored weapon; add your holy or unholy trait.",
            "Hit", "All allies gain +2 circumstance to the triggering save; +3 on a critical hit."),
        ["rapid-response"] = Reaction("Trigger", "An ally is reduced to 0 HP.",
            "Effect", "Stride towards that ally with a +10 ft circumstance bonus to Speed during this movement."),
        ["aggressive-block-fighter"] = new(ActionUseKind.FreeAction, Rows("Trigger", "You Shield Block an adjacent opponent of your size or smaller", "Effect", "The opponent chooses to be moved 5 ft or become off-guard until your next turn", "Direction", "You choose; an object, difficult terrain, or another creature prevents movement and applies off-guard", "Powerful Shove", "Allows opponents up to two sizes larger")),
        ["guardians-deflection-fighter"] = Reaction("Trigger", "An attack hits an ally within your melee weapon's reach", "Requirements", "One one-handed melee weapon and nothing else held; you can see the attacker", "Effect", "+2 circumstance AC against that attack, only if it changes the outcome"),
        ["nimble-dodge"] = Reaction("Trigger", "A creature attacks you.", "Requirements", "You are neither encumbered nor blinded.",
            "Effect", "+2 circumstance AC against the triggering attack"),
        ["reactive-shield-fighter"] = Reaction("Trigger", "A melee Strike would hit you.", "Requirements", "You wield a shield.",
            "Effect", "Raise your shield. Its AC bonus applies to the triggering attack and lasts until your next turn."),
        ["opportune-backstab"] = Reaction("Trigger", "An ally hits a foe in your melee reach with a melee attack.",
            "Range", "Melee reach", "Defense", "Attack vs AC", "Damage", "Melee Strike damage"),
        ["reactive-strike"] = Reaction("Trigger", "A foe in your melee reach moves, uses a manipulate action, or makes a ranged attack.",
            "Range", "Melee reach", "Defense", "Attack vs AC; no multiple attack penalty", "Damage", "Melee Strike damage",
            "Critical hit", "Disrupt a triggering manipulate action."),
        ["reactive-strike-barbarian"] = Reaction("Trigger", "A foe in your melee reach moves, uses a manipulate action, or makes a ranged attack.",
            "Range", "Melee reach", "Defense", "Attack vs AC; no multiple attack penalty", "Damage", "Melee Strike damage",
            "Critical hit", "Disrupt a triggering manipulate action."),
        ["blood-rising"] = Reaction("Trigger", "A creature targets you with a spell of your bloodline's tradition.",
            "Effect", "Generate a blood magic effect on yourself or that creature", "Duration", "Until the start of your next turn"),
        ["divine-grace"] = Reaction("Trigger", "You are about to roll a saving throw against a spell.",
            "Effect", "+2 circumstance to the triggering save"),
        ["stand-still"] = Reaction("Trigger", "An adjacent foe moves.", "Range", "5 ft", "Defense", "Attack vs AC",
            "Damage", "Melee Strike damage", "Critical hit", "Disrupt the triggering movement."),
        ["disrupt-prey"] = Reaction("Trigger", "Your hunted prey in your melee reach moves or uses a manipulate action.", "Range", "Melee reach",
            "Defense", "Attack vs AC", "Damage", "Melee Strike damage", "Critical hit", "Disrupt the triggering action."),
        ["flashy-dodge"] = Reaction("Trigger", "A creature you can see attacks you.", "Requirements", "You are not encumbered.",
            "Effect", "+2 circumstance AC against the attack", "On a miss", "Gain panache until the end of your next turn."),
        ["charmed-life"] = Reaction("Trigger", "You are about to roll a saving throw.", "Effect", "+2 circumstance to the save",
            "On a success", "Gain panache until the end of your next turn."),
        ["youre-next"] = Reaction("Trigger", "You reduce an enemy to 0 HP.", "Range", "60 ft", "Targets", "1 other enemy",
            "Check", "Intimidation vs Will DC; +2 circumstance"),
        ["counterspell-prepared"] = Reaction("Trigger", "A foe casts a spell you have prepared and you can see it.",
            "Cost", "Expend one prepared copy of that spell", "Check", "Counteract the triggering spell"),
        ["convincing-illusion"] = Reaction("Trigger", "A creature succeeds, but not critically, at disbelieving an illusion spell you cast.",
            "Requirements", "Within 30 ft of the creature and the illusion.", "Check", "Deception vs Perception DC",
            "Success", "The creature fails to disbelieve the illusion."),
        ["disarming-block"] = new(ActionUseKind.FreeAction, Rows("Trigger", "You Shield Block a melee Strike from a held weapon.",
            "Check", "Athletics vs Reflex DC", "Requirements", "A free hand is not required.")),
    };

    private static ActionDetail ReactiveShield() => new()
    {
        Id = "reactive-shield", Name = "Reactive Shield", Use = ActionUseKind.Reaction,
        Fields = ReactionRules["reactive-shield-fighter"].Fields,
    };

    private static readonly IReadOnlyDictionary<string, string[]> RelatedActions = new Dictionary<string, string[]>
    {
        ["healing-hands"] = ["heal"], ["communal-healing"] = ["heal"],
        ["directed-channel"] = ["heal", "harm"], ["selective-energy"] = ["heal", "harm"],
        ["turn-undead"] = ["heal", "harm"], ["divine-weapon"] = ["heal", "harm", "strike"],
        ["raging-intimidation"] = ["demoralize"], ["intimidating-glare"] = ["demoralize"],
        ["intimidating-prowess"] = ["demoralize"], ["distracting-feint"] = ["feint"],
        ["tumble-behind-swashbuckler"] = ["tumble-through"], ["mobility"] = ["stride"],
        ["guarded-movement"] = ["stride"], ["fleet"] = ["stride"], ["furious-footfalls-barbarian"] = ["stride", "rage"],
        ["dread-striker"] = ["strike"], ["gang-up"] = ["strike"], ["sly-striker"] = ["strike"],
        ["dual-thrower"] = ["double-slice"], ["shield-warden-fighter"] = ["shield-block"],
        ["quick-shield-block"] = ["shield-block"], ["reflexive-shield"] = ["raise-a-shield"],
        ["second-wind-barbarian"] = ["rage"], ["quick-tempered-barbarian"] = ["rage"],
        ["finishing-follow-through"] = ["confident-finisher"], ["security"] = ["shields-of-the-spirit"],
        ["mercy-body"] = ["lay-on-hands"], ["mercy-grace"] = ["lay-on-hands"], ["mercy-mind"] = ["lay-on-hands"],
        ["stunning-blows"] = ["flurry-of-blows"], ["mental-buffer"] = ["unleash-psyche"],
        ["combination-finisher"] = ["confident-finisher"], ["precise-finisher"] = ["confident-finisher"],
        ["esoteric-warden"] = ["exploit-vulnerability"], ["sympathetic-vulnerabilities"] = ["exploit-vulnerability"],
        ["eidolons-retort"] = ["reactive-strike"], ["force-fang"] = ["force-fang"],
        ["medic-dedication"] = ["battle-medicine"],
        ["steady-spellcasting"] = ["cast-a-spell"], ["steady-spellcasting-flick"] = ["cast-a-spell"],
        ["steady-spellcasting-tharr"] = ["cast-a-spell"], ["spell-penetration"] = ["cast-a-spell"],
        ["irresistible-magic"] = ["cast-a-spell"], ["cast-down"] = ["heal", "harm"],
        ["divine-infusion"] = ["heal", "harm"],
        ["channel-smite"] = ["strike", "heal", "harm"], ["raise-symbol"] = ["raise-a-shield"],
        ["restorative-strike"] = ["heal", "harm", "strike"],
        ["divine-rebuttal"] = ["strike"],
        ["versatile-font"] = ["heal", "harm"],
        ["cantrip-expansion"] = ["cast-a-spell"], ["advanced-school-spell"] = ["cast-a-spell"],
    };
}
