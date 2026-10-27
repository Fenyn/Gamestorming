using System.Linq;
using PF2e.RuleEvents.Features;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericFoundations()
    {
        var build = new FreeplayBuild { HeroId = "tharr" }; var cleric = PresetCharacters.BuildFreeplay(build, 2);
        Check("Seven first-level Cleric feats have native freeplay entries", ClericFeatCatalog.Ids.Count(id => ClericFeatCatalog.Create(id).LevelRequirement == 1) == 7
            && ClericFeatCatalog.Ids.Where(id => id is not ("domain-initiate" or "expanded-domain-initiate"))
                .All(id => FreeplayOptions.Find(id).Heroes.Contains("tharr"))
            && PF2e.Spellcasting.ClericDomainCatalog.Ids.All(id => FreeplayOptions.Find("domain-initiate-" + id).Heroes.Contains("tharr")));
        Check("Healing Hands and Reach Spell remain starting Cleric options", new[] { "healing-hands", "reach-spell" }
            .All(id => FreeplayOptions.StarterUnlocks.Contains(id) && FreeplayOptions.Find(id).Level == 1));
        Check("Font prerequisites distinguish Healing Hands and Harming Hands", ClericFeatCatalog.Create("healing-hands").MeetsPrerequisites(cleric)
            && !ClericFeatCatalog.Create("harming-hands").MeetsPrerequisites(cleric));
        Check("Divine Castigation requires sanctification and Deadly Simplicity requires a simple or unarmed favored weapon",
            ClericFeatCatalog.Create("divine-castigation").MeetsPrerequisites(cleric) && !ClericFeatCatalog.Create("deadly-simplicity").MeetsPrerequisites(cleric));
        Check("Communal Healing uses its published second-level access", FreeplayOptions.Find("communal-healing").Level == 2
            && FreeplayOptions.Find("communal-healing").Factory() is CommunalHealingFeature);
        foreach (string id in new[] { "sap-life", "panic-the-dead", "rapid-response", "widen-spell" })
        {
            var option = FreeplayOptions.Find(id);
            var selected = new FreeplayBuild { HeroId = "tharr", Picks = [new(2, FreeplayOptions.Class, id)] };
            var replayed = PresetCharacters.BuildFreeplay(selected, 2);
            Check($"Cleric {id} is locked at level two and replays through native feat construction", option.Level == 2
                && !FreeplayOptions.StarterUnlocks.Contains(id) && replayed.Features.ActiveFeatures.Any(f => f.FeatureId == id));
        }
        var cantrips = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "tharr",
            Picks = [new(2, FreeplayOptions.Class, "cantrip-expansion")] }, 2);
        Check("Cleric Cantrip Expansion supplies two extra prepared cantrip slots", cantrips.Spellcasting.CantripCapacity == cleric.Spellcasting.CantripCapacity + 2
            && FreeplayOptions.Find("cantrip-expansion").Heroes.Contains("tharr"));
        var response = Ungilded.Data.ActionDetails.ForOption(FreeplayOptions.Find("rapid-response"));
        Check("Rapid Response has a reaction card with its trigger and movement bonus", response[0].Use == Ungilded.Data.ActionUseKind.Reaction
            && response[0].Fields.Any(f => f.Label == "Trigger" && f.Value.Contains("0 HP"))
            && response[0].Fields.Any(f => f.Label == "Effect" && f.Value.Contains("+10 ft")));
        var progress = new FreeplayProgress { StartingLevel = 2, Party = ["tharr", "player", "arkus", "elara"] };
        var session = new FreeplaySession(progress, Rules); session.Start(9551); session.Run.Drafts.Clear();
        session.Run.Drafts.Add(new() { HeroId = "tharr", Level = 2, Slot = FreeplayOptions.Class, Options = ["communal-healing"] });
        Check("A locked Cleric feat can be taken from a run draft", session.Choose("communal-healing")
            && session.Heroes.Single(h => h.Id == "tharr").Features.ActiveFeatures.OfType<CommunalHealingFeature>().Any());
    }
}
