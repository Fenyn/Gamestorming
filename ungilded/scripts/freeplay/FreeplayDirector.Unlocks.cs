using System.Linq;
using Godot;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowUnlocks() => ShowUnlockChoices(FreeplayOptions.Class);
    private void ShowUnlockChoices(string kind, string? selectedId = null)
    {
        var p = Session.Progress;
        CampDetail("Feats & archetypes", $"Starting loadouts / {p.Points} unlock points", true);
        CampHeading(_assembly.Left, "Feat types");
        var categories = new ButtonGroup();
        foreach (var (id, name) in new[] { (FreeplayOptions.Class, "Class feats"), (FreeplayOptions.Archetype, "Free archetypes"),
            (FreeplayOptions.General, "General feats"), (FreeplayOptions.Skill, "Skill feats") })
        {
            var category = FreeplayOptions.All.Where(o => o.Slot == id && o.Level <= p.StartingLevel).ToArray();
            _assembly.AddChoice(_assembly.Left, name, $"{category.Count(o => p.Unlocked.Contains(o.Id))} / {category.Length} unlocked",
                "", kind == id, categories, () => Guard(() => ShowUnlockChoices(id)));
        }
        var options = FreeplayOptions.All.Where(o => o.Slot == kind && o.Level <= p.StartingLevel
            && o.Factory().Category != PF2e.RuleEvents.FeatureCategory.ClassFeature)
            .OrderBy(o => o.Level).ThenBy(o => o.Name).ToArray();
        var selected = options.FirstOrDefault(o => o.Id == selectedId)
            ?? options.FirstOrDefault(o => p.Unlocked.Contains(o.Id)) ?? options.FirstOrDefault();
        CampContext(_assembly.Middle, $"{options.Length} options");
        var choices = new ButtonGroup();
        void Preview(FreeplayOption option)
        {
            ClearCampPreview();
            var access = FreeplayAccess.Option(option, p, FeatCost);
            CampContext(_assembly.Right, $"Level {option.Level}   /   {option.Slot}");
            CampHeading(_assembly.Right, option.Name);
            CampAccess(_assembly.Right, access, () =>
            { if (p.BuyOption(option.Id, FeatCost)) Save(); ShowUnlockChoices(kind, option.Id); });
            CampAchievement(_assembly.Right, FreeplayAchievements.ForOption(option), () => ShowUnlockChoices(kind, option.Id));
            CampFeatRequirements(_assembly.Right, option);
            _assembly.Right.AddChild(new HSeparator());
            CampOption(_assembly.Right, option);
        }
        CampBrowseSections(_assembly.Middle, options, option => p.Unlocked.Contains(option.Id), option =>
        {
            var access = FreeplayAccess.Option(option, p, FeatCost);
            _assembly.AddChoice(_assembly.Middle, option.Name, OptionContext(option, access), access.Status, option == selected,
                choices, () => Guard(() => Preview(option)), option.Description, access.Owned);
        }, option => !p.Unlocked.Contains(option.Id), availableHeading: "Unlocked");
        if (selected != null) Preview(selected);
    }
}
