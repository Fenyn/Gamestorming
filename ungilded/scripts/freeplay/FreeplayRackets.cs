using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Classes;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public static class FreeplayRackets
{
    public static readonly string[] Available = ["thief", "ruffian", "scoundrel", "mastermind"];
    public static readonly Skill[] KnowledgeSkills = [Skill.Arcana, Skill.Nature, Skill.Occultism, Skill.Religion];
    public static SubclassDefinition Subclass(string racket)
        => Subclass(racket, Skill.Arcana);
    public static SubclassDefinition Subclass(string racket, Skill knowledgeSkill)
    {
        if (racket == "mastermind" && !KnowledgeSkills.Contains(knowledgeSkill)) throw new ArgumentException("Invalid Mastermind knowledge skill.");
        if (racket == "thief")
        {
            var thief = PresetClasses.BuildThiefSubclass(); thief.AdditionalAutoTrainedSkills.Add(Skill.Thievery); return thief;
        }
        CharacterFeature feature = racket switch
        {
            "ruffian" => new RuffianRacketFeature(), "scoundrel" => new ScoundrelRacketFeature(), "mastermind" => new MastermindRacketFeature(),
            _ => throw new ArgumentException($"Unknown Rogue racket: {racket}"),
        };
        feature.FeatureId = racket + "-racket"; feature.DisplayName = RosterFeats.Name(racket) + " racket";
        var result = new SubclassDefinition { DefinitionId = "rogue-" + racket, SubclassName = RosterFeats.Name(racket),
            KeyAbility = AbilityScore.Dexterity, SubclassFeatures = [new LeveledFeature { Level = 1, Feature = feature }],
            AdditionalAutoTrainedSkills = racket == "ruffian" ? [Skill.Intimidation] : racket == "scoundrel" ? [Skill.Deception, Skill.Diplomacy] : [Skill.Society, knowledgeSkill] };
        if (racket == "ruffian") result.ProficiencyOverrides.Add(new() { Target = ProficiencyTarget.MediumArmor, NewProficiency = ProficiencyLevel.Trained });
        return result;
    }
    public static Skill[] TrainedChoices(ClassDefinition definition, FreeplayHero hero)
    {
        int count = definition.AdditionalSkillChoices + Math.Max(0, (hero.Abilities[3] - 10) / 2);
        return hero.Skills.Concat(Enum.GetValues<Skill>()).Distinct().Where(skill => !definition.AutoTrainedSkills.Contains(skill)).Take(count).ToArray();
    }
    public static string Description(string racket) => racket switch
    {
        "thief" => "Use Dexterity instead of Strength for damage with finesse melee weapons and unarmed attacks. Trained in Thievery.",
        "ruffian" => "Sneak Attack works with simple weapons up to d8 and martial or advanced weapons up to d6, with critical specialization against off-guard foes. Trained in Intimidation and medium armor.",
        "scoundrel" => "Successful Feints last through your next turn; critical successes apply to everyone's melee attacks. Trained in Deception and Diplomacy, with a free Step after Feint while wielding an agile or finesse melee weapon.",
        "mastermind" => "Successful Recall Knowledge makes the identified creature off-guard against your attacks until your next turn starts, or for 1 minute on a critical success. Trained in Society and one chosen knowledge skill.",
        _ => "",
    };
}
