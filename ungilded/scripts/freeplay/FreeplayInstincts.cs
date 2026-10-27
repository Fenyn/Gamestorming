using System;
using System.Linq;
using PF2e.Classes;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public static class FreeplayInstincts
{
    public static readonly string[] Available = ["fury", "animal", "dragon", "elemental", "giant", "spirit", "superstition"];
    public static string[] Choices(string instinct) => BarbarianInstinctCatalog.Choices(instinct).ToArray();
    public static DamageType[] EvolutionChoices(string choice) => ElementalEvolutionFeature.AllowedTypes(
        (ElementalInstinctFeature)BarbarianInstinctCatalog.Create("elemental", Choice("elemental", choice)));
    public static DamageType EvolutionDamage(string choice, DamageType? damage)
    {
        var allowed = EvolutionChoices(choice);
        return damage.HasValue && allowed.Contains(damage.Value) ? damage.Value : allowed.Last();
    }
    public static string ChoiceName(string instinct, string choice)
    {
        var parts = choice.Split('-');
        return instinct == "elemental" && parts.Length == 2
            ? RosterFeats.Name(parts[0]) + (parts[0] == parts[1] ? "" : " / " + RosterFeats.Name(parts[1])) : RosterFeats.Name(choice);
    }
    public static string ChoiceDescription(string instinct, string choice) => BarbarianInstinctCatalog.Create(instinct, choice) switch
    {
        AnimalInstinctFeature animal => string.Join("; ", animal.BestialAttacks.Select(w => w.EntanglingWeb ? "Web: range increment 15 feet, no damage. First hit slows by 10 feet for 1 round; a second hit immobilizes until Escape against class DC."
            : $"{w.ItemName}: {w.DamageDice} {w.DamageType.ToString().ToLowerInvariant()}"
            + (w.Traits == null ? "" : " (" + string.Join(", ", w.Traits.Traits.Select(t => t.TraitId)) + ")"))),
        DragonInstinctFeature dragon => $"{RosterFeats.Name(dragon.Tradition)}; {dragon.DragonDamageType.ToString().ToLowerInvariant()} breath and Rage damage.",
        ElementalInstinctFeature elemental => $"{elemental.PrimaryDamage} Rage damage.",
        _ => ""
    };
    public static string Choice(string instinct, string choice)
    {
        var choices = Choices(instinct);
        if (instinct == "animal" && string.IsNullOrEmpty(choice)) return "ape";
        return choices.Contains(choice) ? choice : choices.FirstOrDefault() ?? "";
    }
    public static ClassDefinition Class(FreeplayBuild build, int level)
    {
        var definition = WayfarerClasses.Build("Barbarian", level);
        definition.ClassFeatures.Single(f => f.Feature is Ungilded.Rules.WayfarerFeature).Feature
            = new Ungilded.Rules.WayfarerFeature("Barbarian", RosterFeats.Name(build.Instinct) + " instinct");
        definition.ClassFeatures.RemoveAll(f => f.Feature is FuryInstinctFeature);
        definition.ClassFeatures.Add(new LeveledFeature { Level = 1,
            Feature = BarbarianInstinctCatalog.Create(build.Instinct, Choice(build.Instinct, build.InstinctChoice)) });
        return definition;
    }
    public static string Description(string instinct) => instinct switch
    {
        "fury" => "Gain an additional level 1 Barbarian feat. Rage deals 3 additional damage.",
        "animal" => "Gain the selected animal's unarmed attacks during Rage. Weapons cannot be used while raging.",
        "dragon" => "Choose a dragon. Each Rage can use 4 additional damage of its breath type.",
        "elemental" => "Choose an element and damage type. Rage adds 4 damage of that type and conceals you against ranged attacks.",
        "giant" => "Use an oversized weapon for 6 additional Rage damage and clumsy 1 while wielding it.",
        "spirit" => "Each Rage can use 3 additional spirit damage and ghost touch.",
        "superstition" => "Rage adds 3 damage, or 4 against spellcasters witnessed in the last hour, grants +2 status to saves against magic, and heals your Rage temporary HP amount once per 10 minutes. Learning or casting spells suppresses this instinct until 24 hours of downtime, and willingly accepting magic while raging makes you frightened 1 while it affects you.",
        _ => throw new ArgumentException("Unknown Barbarian instinct.")
    };
}
