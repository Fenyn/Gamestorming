using System;
using Ungilded.Data;
using Ungilded.Rules;
using PF2e.Classes;
using PF2e.Companions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;

namespace Ungilded.Presets;

/// <summary>Hilde's eidolon: a beast eidolon (Impossible Magic) made of stone.</summary>
public static partial class PresetCharacters
{
    private const int AlacritousFeet = 10;

    public static PF2eCharacter BuildStoneEidolon(PF2eCharacter summoner)
    {
        var definition = new ClassDefinition
        {
            DefinitionId = "beast-eidolon", ClassName = "Stone eidolon", HitPointsPerLevel = 10, KeyAbility = AbilityScore.Strength,
            UnarmedAttackProficiency = ProficiencyLevel.Trained, UnarmoredProficiency = ProficiencyLevel.Trained,
            FortitudeProficiency = ProficiencyLevel.Expert, ReflexProficiency = ProficiencyLevel.Trained, WillProficiency = ProficiencyLevel.Expert,
            PerceptionProficiency = ProficiencyLevel.Trained,
        };
        definition.ProficiencyProgressions.Add(new() { Level = 3, Target = ProficiencyTarget.Perception, NewProficiency = ProficiencyLevel.Expert });
        definition.ProficiencyProgressions.Add(new() { Level = 5, Target = ProficiencyTarget.UnarmedAttack, NewProficiency = ProficiencyLevel.Expert });
        definition.ProficiencyProgressions.Add(new() { Level = 9, Target = ProficiencyTarget.Reflex, NewProficiency = ProficiencyLevel.Expert });
        var result = BuildChassis(new ChassisSpec
        {
            Id = summoner.Id + "-eidolon", Name = "Stone Eidolon", TeamId = summoner.TeamId, Level = summoner.Stats.Level, BaseClass = definition,
            Combo = new VariantComboDefinition { Id = "beast-eidolon", DisplayName = "Stone eidolon", Description = "Hilde's bonded companion",
                Subclass = new SubclassDefinition { DefinitionId = "beast-eidolon", SubclassName = "Stone eidolon", KeyAbility = AbilityScore.Strength } },
            Strength = 18, Dexterity = 14, Constitution = 16, Intelligence = 8, Wisdom = 12, Charisma = 10,
            MainHand = EidolonAttack("Stone fist", 8, DamageType.Bludgeoning),
            Armor = new ArmorDefinition { ItemName = "Stone hide", Category = ArmorCategory.Unarmored, ACBonus = 2, DexCap = 3 },
        });
        result.Features.GrantFeature(new EidolonFeature(summoner));
        foreach (var skill in Enum.GetValues<Skill>()) result.Skills.SetProficiency(skill, summoner.Skills.GetProficiency(skill));
        if (RosterFeats.Has(summoner, "alacritous-action")) result.Stats.BaseSpeedInFeet += AlacritousFeet;
        if (RosterFeats.Has(summoner, "eidolons-retort"))
            result.Features.GrantFeature(new ReactiveStrikeFeature { FeatureId = "eidolons-retort", DisplayName = "Eidolon's Retort", Category = FeatureCategory.ClassFeat });
        CompanionRules.Bind(summoner, result, CompanionProfile.Eidolon());
        return result;
    }

    internal static WeaponDefinition EidolonAttack(string name, int die, DamageType type, params string[] traits)
    {
        var attack = new WeaponDefinition { ItemName = name, Category = WeaponCategory.Unarmed, Group = WeaponGroup.Brawling,
            DamageDice = new DiceFormula(1, die, 0), DamageType = type, Traits = new TraitCollection() };
        foreach (string trait in traits)
            attack.Traits.AddTrait(new TraitDefinition { TraitId = trait, DisplayName = char.ToUpperInvariant(trait[0]) + trait[1..] });
        return attack;
    }
}
