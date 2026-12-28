using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Classes;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>Sorcerer bloodline choices for freeplay: the Remaster bloodlines from the Core catalog.</summary>
public static class FreeplayBloodlines
{
    public static readonly string[] Available = SorcererBloodlineCatalog.Ids
        .Where(id => SorcererBloodlineCatalog.Get(id).Remaster).OrderBy(id => id).ToArray();

    public static string[] Choices(string bloodline) => SorcererBloodlineCatalog.Has(bloodline)
        ? SorcererBloodlineCatalog.Choices(bloodline).ToArray() : [];

    /// <summary>The saved sub-choice when it belongs to the bloodline, otherwise its default.</summary>
    public static string Choice(string bloodline, string? choice) => new SorcererChoice(bloodline, choice).ChoiceId ?? "";

    public static SorcererChoice ChoiceFor(FreeplayBuild build) => new(build.Bloodline, build.BloodlineChoice, Signatures(build));

    /// <summary>The signature spell the player picked for each rank, or null.</summary>
    public static Func<int, string?> Signatures(FreeplayBuild build) => rank => build.Signatures.FirstOrDefault(s => s.Rank == rank)?.SpellId;

    public static ClassDefinition Class(FreeplayBuild build, int level) => WayfarerClasses.Build("Sorcerer", level, ChoiceFor(build));

    public static string Name(string bloodline) => SorcererBloodlineCatalog.Has(bloodline)
        ? SorcererBloodlineCatalog.Get(bloodline).DisplayName : bloodline;

    public static string ChoiceName(string bloodline, string choice)
        => SorcererBloodlineCatalog.Get(bloodline).FindChoice(choice)?.DisplayName ?? choice;

    /// <summary>Label for the loadout button: the bloodline and its sub-choice.</summary>
    public static string Label(FreeplayBuild build)
    {
        var choice = new SorcererChoice(build.Bloodline, build.BloodlineChoice);
        return choice.ChoiceId is { } id ? $"{Name(choice.BloodlineId)} ({ChoiceName(choice.BloodlineId, id)})" : Name(choice.BloodlineId);
    }

    public static string Description(string bloodline)
    {
        var definition = SorcererBloodlineCatalog.Get(bloodline);
        string tradition = definition.Tradition == SpellcastingTradition.None
            ? "Tradition from the dragon." : $"{definition.Tradition} tradition.";
        return $"{tradition} Focus spell: {SpellName(definition.InitialFocusSpellId)}. "
            + $"Blood magic ({definition.BloodMagicName}): {BloodMagic.GetValueOrDefault(definition.BloodMagicId, "none.")}";
    }

    public static string ChoiceDescription(string bloodline, string choice)
    {
        var definition = SorcererBloodlineCatalog.Get(bloodline);
        var option = definition.FindChoice(choice);
        if (option == null) return "";
        string damage = option.DamageType?.ToString().ToLowerInvariant() ?? "";
        if (option.Tradition is { } tradition) return $"{tradition} tradition. Flurry of Claws deals {damage} damage.";
        string cantrip = definition.GetGiftSpellId(0, option) is { } id ? $" Granted cantrip: {SpellName(id)}." : "";
        return $"Blood magic and Elemental Toss deal {damage} damage.{cantrip}";
    }

    private static string SpellName(string? id) => id != null && SpellCatalog.TryCreate(id, out var spell)
        ? spell.ActionName : string.Join(' ', (id ?? "").Split('-').Select(w => w.Length == 0 ? w : char.ToUpperInvariant(w[0]) + w[1..]));

    /// <summary>Blood magic triggers on a bloodline focus spell, or a granted spell cast from a slot.</summary>
    private static readonly Dictionary<string, string> BloodMagic = new()
    {
        ["eerie-veil"] = "a target takes a -1 status penalty to Will saves, or you gain +2 status to Will saves, for 1 round.",
        ["call-the-storm"] = "you gain +2 status to Reflex saves for 1 round, or a target takes 1 electricity damage per spell rank.",
        ["divine-aura"] = "you or one target gain +1 status to saving throws for 1 round.",
        ["corruption-of-sin"] = "a target takes a -1 status penalty to AC, or you gain +2 status to Intimidation, for 1 round.",
        ["tongue-of-flame"] = "a target takes 1 fire damage per spell rank, or you gain +2 status to Deception for 1 round.",
        ["scaly-hide"] = "you or one target gain +1 status to AC for 1 round.",
        ["elemental-fury"] = "you gain +2 status to Intimidation for 1 round, or a target takes 1 damage per spell rank.",
        ["cloak-of-ribbons"] = "you are concealed for 1 round, or gain +2 status to Performance for 1 round.",
        ["retributive-spite"] = "the first creature that damages you before your next turn takes 4 mental damage per spell rank, basic Will save. If none does, you gain temporary Hit Points equal to the spell rank.",
        ["imperious-defense"] = "+1 status to AC or to saving throws until your next turn.",
        ["stolen-life"] = "temporary Hit Points equal to the spell rank until your next turn, or a target takes 1 void damage per spell rank.",
    };
}
