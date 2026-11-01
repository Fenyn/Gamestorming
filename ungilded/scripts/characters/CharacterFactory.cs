using System;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents;

namespace Ungilded.Characters;

/// <summary>Assembles the shared PC components and grants level-1 features.</summary>
public static class CharacterFactory
{
    public static PF2eCharacter Build(CharacterBuildSpec spec)
    {
        ArgumentNullException.ThrowIfNull(spec);
        ArgumentNullException.ThrowIfNull(spec.Class);
        ArgumentNullException.ThrowIfNull(spec.BuildChoices);
        var modifiers = new ModifierStack();
        var stats = new PF2eCharacterStats(modifiers)
        {
            CharacterClass = spec.Class,
            Ancestry = spec.Ancestry,
            Heritage = spec.Heritage,
            Background = spec.Background,
            Level = 1,
            Strength = spec.Strength,
            Dexterity = spec.Dexterity,
            Constitution = spec.Constitution,
            Intelligence = spec.Intelligence,
            Wisdom = spec.Wisdom,
            Charisma = spec.Charisma,
            BaseSpeedInFeet = spec.BaseSpeedInFeet,
        };
        var character = new PF2eCharacter
        {
            Id = spec.Id,
            Name = spec.Name,
            TeamId = spec.TeamId,
            Stats = stats,
            StatProvider = stats,
            Modifiers = modifiers,
            Combat = new CombatState(),
            RuleEvents = new RuleEventBus(),
            Actions = new ActionResource(),
            BuildChoices = spec.BuildChoices,
        };

        character.DefenseProfile = new DefenseProfile(character.RuleEvents);
        character.Health = new Health(character, usesDying: true);
        character.Health.Initialize();
        character.CooldownTracker = new AbilityCooldownTracker();
        var appendages = new AppendageTracker(AppendageLayout.Humanoid());
        character.Appendages = appendages;
        ShieldManager? shield = null;
        if (spec.Shield != null)
        {
            shield = new ShieldManager(character, appendages);
            shield.SetEquippedShield(spec.Shield);
        }
        character.Equipment = new EquipmentHolder(appendages, shield!, modifiers);
        character.Equipment.SetStartingLoadout(spec.MainHand, spec.OffHand, spec.Armor);
        character.Equipment.Initialize();

        character.Conditions = new ConditionTracker(character, character.Actions, modifiers, character.DefenseProfile);
        character.Health.DyingSystem = new DyingSystem(character, character.Health, character.Conditions);
        character.Skills = new SkillProficiencies();
        character.Skills.ApplyClassSkills(spec.Class);
        if (spec.Background != null)
            foreach (var skill in spec.Background.GrantedSkills)
                character.Skills.SetProficiency(skill, ProficiencyLevel.Trained);
        foreach (var skill in spec.TrainedSkills)
            character.Skills.SetProficiency(skill, ProficiencyLevel.Trained);
        foreach (var lore in spec.TrainedLores)
            character.Skills.SetSpecificLore(lore, ProficiencyLevel.Trained);

        spec.ConfigureSpellcasting?.Invoke(character, stats);
        var features = new FeatureHolder();
        character.Features = features;
        features.Initialize(character);
        if (spec.ChooseFeats != null)
            foreach (var feat in spec.ChooseFeats(character))
                features.AddChosenFeat(new LeveledFeature { Level = 1, Feature = feat });
        features.ResolveAndGrantFeatures();
        SpellcastingMaterials.Give(character);
        return character;
    }
}
