using System.Linq;
using Ungilded.Combat;
using Ungilded.Data;
using Ungilded.Freeplay;
using PF2e.RuleEvents.Features;

namespace Ungilded.Dev;

/// <summary>Wizard feat coverage: every Remaster wizard feat of levels 1 to 6 is in Core, offered to Fenwick, and its action has a chip.</summary>
public partial class SkillOutcomeSpike
{
    private void CheckWizardFeatRange()
    {
        foreach (int level in new[] { 1, 2, 4, 6 })
        {
            var source = FeatLookup.ClassFeats("wizard", level).Where(feat => feat.Level == level && IsRemaster(feat.Slug)).ToArray();
            Check($"Wizard source has Remaster level-{level} feats", source.Length > 0);
            foreach (var feat in source)
            {
                bool registered = WizardFeatCatalog.Contains(feat.Slug);
                Check($"{feat.Slug}: Wizard catalog entry", registered);
                if (!registered) continue;
                Check($"{feat.Slug}: source level {level}", WizardFeatCatalog.Create(feat.Slug).LevelRequirement == level);
                string optionId = feat.Slug switch { "widen-spell" => "widen-spell-fenwick", "bespell-strikes" => "bespell-strikes-fenwick", _ => feat.Slug };
                Check($"{feat.Slug}: Fenwick freeplay option", FreeplayOptions.All.Any(option => option.Id == optionId
                    && option.Heroes.Contains("fenwick") && option.Level <= level));
                // Familiar commands are companion actions with their own host wiring.
                if (feat.Slug == FamiliarFeature.Id) continue;
                foreach (var action in WizardFeatCatalog.Create(feat.Slug).GrantedActions)
                    Check($"{feat.Slug}: action chip {action.ActionId}", SkillActionCatalog.Get(action.ActionId) != null);
            }
        }
        foreach (string legacy in new[] { "spell-penetration", "advanced-school-spell" })
            Check($"{legacy}: not offered", FreeplayOptions.All.All(option => option.Id != legacy));
    }
}
