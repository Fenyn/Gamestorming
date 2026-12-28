using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;

namespace Ungilded.Rules;

/// <summary>What the player chooses before a class action's target, by action id.</summary>
internal static class ClassActionOptions
{
    private static readonly IReadOnlyList<ActionOption> None = Array.Empty<ActionOption>();

    internal static IReadOnlyList<ActionOption> For(string actionId, ICharacter actor) => actionId switch
    {
        "spellstrike" => SpellstrikeSpells.Available(actor)
            .Select(spell => new ActionOption(spell.Key, SpellstrikeAction.Label(spell), spell.Spell.Description ?? "", spell.Spell)).ToList(),
        "arcane-cascade" => MagusActions.CascadeTypes(actor).Select(type => Of(type)).ToList(),
        "chalice" => ThaumaturgeActions.ChaliceOptions(actor),
        "lay-on-hands" => ChampionFeats.LayOnHandsOptions(actor),
        "shields-of-the-spirit" => ChampionFeats.ShieldOptions(actor),
        "amped-message" => PsychicActions.MessagesOf(actor),
        ForbiddenThought.Id or ForbiddenThought.Amped => ForbiddenThought.Locks,
        ContagiousIdea.Id or ContagiousIdea.Amped => ContagiousIdea.Thoughts,
        "blood-ward" => WitchHexes.WardKinds(actor),
        "needle-of-vengeance" => WitchHexes.Wards(actor),
        "elemental-betrayal" => WitchHexes.Elements,
        "evolution-surge" => EidolonLink.SurgeOptions(actor),
        _ => None,
    };

    private static ActionOption Of(DamageType type) => new(type.ToString(), type.ToString());
}
