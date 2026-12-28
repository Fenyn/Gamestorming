using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using Ungilded.Rules;

namespace Ungilded.Presets;

/// <summary>The skill feats that change something in a fight.</summary>
public static class SkillFeats
{
    /// <param name="Skills">The hero must be trained in one of these.</param>
    public sealed record Row(string Id, string Name, int Level, Skill[] Skills, string Description, Func<CharacterFeature> Rules);

    /// <summary>Skills with a check that a hero rolls in a fight. Stealth is left out: Hide and Sneak share one die between foes.</summary>
    private static readonly Skill[] Assured =
    [
        Skill.Acrobatics, Skill.Arcana, Skill.Athletics, Skill.Crafting, Skill.Deception, Skill.Diplomacy, Skill.Intimidation,
        Skill.Medicine, Skill.Nature, Skill.Occultism, Skill.Religion, Skill.Society,
    ];

    public static readonly IReadOnlyList<Row> All =
    [
        new("bon-mot", "Bon Mot", 1, [Skill.Diplomacy], BonMotAction.Text, () => new CharacterFeature { GrantedActions = [new BonMotAction()] }),
        new("no-cause-for-alarm", "No Cause for Alarm", 1, [Skill.Diplomacy], NoCauseForAlarm.Spec.Description,
            () => new CharacterFeature { GrantedActions = [FeatActions.Create(NoCauseForAlarm.Id)] }),
        new("titan-wrestler", "Titan Wrestler", 1, [Skill.Athletics], "You can Disarm, Grapple, Reposition, Shove and Trip creatures two sizes larger than you.", () => new CharacterFeature()),
        new(StifleFlamesFeat.Id, "Stifle Flames", 1, [Skill.Nature, Skill.Survival], "Your flat check to end persistent fire damage has DC 10 instead of 15.", () => new StifleFlamesFeat()),
        .. Assured.Select(skill => new Row($"assurance-{skill.ToString().ToLowerInvariant()}", $"Assurance ({skill})", 1, [skill],
            $"When you make {(skill is Skill.Acrobatics or Skill.Arcana or Skill.Athletics or Skill.Intimidation or Skill.Occultism ? "an" : "a")} {skill} check, you can take 10 + your proficiency bonus instead of rolling. No other bonus or penalty applies.",
            () => new AssuranceFeature(skill))),
    ];

    public static CharacterFeature Build(Row row)
    {
        var feature = row.Rules();
        (feature.FeatureId, feature.DisplayName, feature.Description) = (row.Id, row.Name, row.Description);
        (feature.Category, feature.LevelRequirement) = (FeatureCategory.SkillFeat, row.Level);
        return feature;
    }
}
