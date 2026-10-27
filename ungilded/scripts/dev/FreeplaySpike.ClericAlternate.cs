using System.Linq;
using System.Text.Json;
using PF2e.RuleEvents.Features;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericAlternateAccess()
    {
        foreach (var (id, level) in new[] { ("sacred-ground", 4), ("divine-rebuttal", 6), ("expanded-domain-initiate-repose", 4) })
            Check($"{id} is unlockable at its printed Cleric level", FreeplayOptions.Find(id).Level == level
                && !FreeplayOptions.StarterUnlocks.Contains(id));
        var build = new FreeplayBuild { HeroId = "tharr", Doctrine = "cloistered-cleric", DoctrineDomain = "truth",
            Picks = [new(4, FreeplayOptions.Class, "expanded-domain-initiate-repose"), new(6, FreeplayOptions.Class, "divine-rebuttal")] };
        var saved = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(build.Copy()))!;
        var hero = PresetCharacters.BuildFreeplay(saved, 6);
        Check("Saved Cleric builds restore the alternate domain and Divine Rebuttal", hero.Features.ActiveFeatures.OfType<ExpandedDomainInitiateFeature>()
                .Any(feature => feature.Domain.DefinitionId == "repose") && hero.Features.ActiveFeatures.OfType<DivineRebuttalFeature>().Any()
            && hero.Spellcasting.LeveledSpells.Any(spell => spell.SpellId == "share-burden") && hero.Spellcasting.MaxFocusPoints == 2);
        var cards = ActionDetails.ForOption(FreeplayOptions.Find("expanded-domain-initiate-repose"));
        Check("The alternate domain shows its granted focus reaction as a separate detail", cards.Any(card => card.Id == "share-burden"
            && card.Use == ActionUseKind.Reaction && card.Fields.Any(field => field.Label == "Relation" && field.Value == "Granted focus spell")));
        var noDomain = new FreeplayBuild { HeroId = "tharr" }; var plain = PresetCharacters.BuildFreeplay(noDomain, 4);
        Check("Expanded Domain Initiate requires an initial domain", FreeplayOptions.Eligible(noDomain, new(4, FreeplayOptions.Class), plain)
            .All(option => option.Id != "expanded-domain-initiate-repose"));
    }
}
