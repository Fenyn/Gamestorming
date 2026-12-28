using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using Ungilded.Rules;

namespace Ungilded.Presets;

/// <summary>The class feats of levels 1 to 4 whose rules live in this project.</summary>
public static class LowLevelFeats
{
    public sealed record Row(string Id, string Name, int Level, string Hero, string Description, Func<CharacterFeature> Rules);

    private static CharacterFeature Plain() => new();
    private static Row Action(string id, int level, string hero, Func<CharacterFeature>? rules = null)
        => FeatActions.Find(id) is { } spec ? new(id, spec.Name, level, hero, spec.Description, rules ?? Plain)
            : throw new ArgumentOutOfRangeException(nameof(id), id, "No feat action.");

    public static readonly IReadOnlyList<Row> All =
    [
        Action("desperate-prayer", 1, "aldric"),
        Action("defensive-advance", 1, "aldric"),
        new(DivineHealthFeat.Id, "Divine Health", 2, "aldric", "+2 status to saves against diseases and poisons, and a success is a critical success. The same bonus applies to flat checks to end persistent poison damage. Allies in your aura get +1.", () => new DivineHealthFeat()),
        new("mercy-body", "Mercy of the Body", 4, "aldric", "Lay on Hands can cost 2 actions to also counteract blinded, dazzled, deafened, enfeebled or sickened.", Plain),
        new("mercy-grace", "Mercy of Grace", 4, "aldric", "Lay on Hands can cost 2 actions to also counteract clumsy, grabbed or paralyzed.", Plain),
        new("mercy-mind", "Mercy of the Mind", 4, "aldric", "Lay on Hands can cost 2 actions to also counteract fleeing, frightened or stupefied.", Plain),
        new(ChampionFeats.Security, "Security", 4, "aldric", "Shields of the Spirit can cost 2 actions to also shield one ally in your aura for 1 minute, wherever it goes.", Plain),
        Action(MonkStances.Tiger, 1, "josen", () => new TigerStanceFeat()),
        Action(MonkStances.Crane, 1, "josen", () => new CraneStanceFeat()),
        new("crushing-grab", "Crushing Grab", 2, "josen", "A successful Grapple also deals bludgeoning damage equal to your Strength modifier.", () => new CrushingGrabFeat()),
        Action("hunted-shot", 1, "thistle"),
        Action("twin-takedown", 1, "thistle"),
        new("disrupt-prey", "Disrupt Prey", 4, "thistle", "Reaction when your hunted prey in reach moves or uses a manipulate action: make a melee Strike against it. A critical hit disrupts the action.", () => new DisruptPreyFeat()),
        new("flashy-dodge", "Flashy Dodge", 1, "raven", "Reaction when a creature attacks you: gain +2 circumstance AC against that attack. If it misses, you gain panache until the end of your next turn.", () => new FlashyDodgeFeat()),
        Action("extravagant-parry", 1, "raven", () => new ExtravagantParryFeat()),
        new("charmed-life", "Charmed Life", 2, "raven", "Reaction before you roll a save: gain +2 circumstance to that save. If it succeeds, you gain panache until the end of your next turn.", () => new CharmedLifeFeat()),
        new(FinishingFollowThrough.Id, "Finishing Follow-Through", 2, "raven", "You gain panache when your finisher reduces a foe to 0 HP.", () => new FinishingFollowThrough()),
        Action("unbalancing-finisher", 2, "raven"),
        Action("even-the-odds", 4, "raven"),
        Action(ThaumaturgeFeats.Disharmony, 1, "hazel", () => new DivineDisharmonyFeat()),
    ];

    public static CharacterFeature Build(Row row)
    {
        var feature = row.Rules();
        (feature.FeatureId, feature.DisplayName, feature.Description) = (row.Id, row.Name, row.Description);
        (feature.Category, feature.LevelRequirement) = (FeatureCategory.ClassFeat, row.Level);
        if (FeatActions.Find(row.Id) != null) feature.GrantedActions.Add(FeatActions.Create(row.Id));
        return feature;
    }
}
