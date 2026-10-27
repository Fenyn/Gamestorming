using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckBrowseAvailability(FreeplayDirector screen, SquadAssembly ui)
    {
        var progress = screen.Session.Progress;
        int initialLevel = progress.StartingLevel;
        foreach (var resolution in DetailResolutions)
        {
            GetWindow().Size = resolution;
            screen.ShowRoster();
            var roster = ui.Left.GetChildren().OfType<Button>().ToArray();
            Check($"roster retains every character at {resolution}", roster.Length == FreeplayRoster.All.Count);
            var locked = roster.First(row => row.GetNode<Label>("%RowStatus").Text == "Locked");
            Press(locked);
            Check($"locked roster row stays dim and inspectable at {resolution}", IsDim(locked, "%RowName")
                && !locked.Disabled && locked.ButtonPressed);
            await OptionCapture("availability_roster");

            screen.ShowAchievements();
            var milestones = ui.Middle.GetChildren().OfType<AssemblyChoice>().ToArray();
            Check($"unearned achievements are dim and inspectable at {resolution}", milestones.Length == FreeplayAchievements.All.Count
                && milestones.All(row => IsDim(row, "%ChoiceName") && !row.Disabled));
            await OptionCapture("availability_achievements");
            progress.Achievements.Add("boss-iron");
            screen.ShowAchievements("boss-iron");
            Check($"earned achievement lights up at {resolution}", !IsDim(ui.Middle.GetChildren().OfType<AssemblyChoice>()
                .Single(row => row.Title == "Iron boss"), "%ChoiceName"));
            progress.Achievements.Remove("boss-iron");

            foreach (int level in new[] { 1, 3, 10 })
            {
                progress.StartingLevel = level;
                foreach (var (kind, title) in new[] { (FreeplayOptions.Class, "Class feats"), (FreeplayOptions.Archetype, "Free archetypes"),
                    (FreeplayOptions.General, "General feats"), (FreeplayOptions.Skill, "Skill feats") })
                {
                    screen.ShowUnlocks(); SelectChoice(ui.Left, title);
                    var expected = FreeplayOptions.All.Where(option => option.Slot == kind && option.Level <= level)
                        .OrderBy(option => !progress.Unlocked.Contains(option.Id)).ThenBy(option => option.Level)
                        .ThenBy(option => option.Name).Select(option => option.Name);
                    var rows = ui.Middle.GetChildren().OfType<AssemblyChoice>().ToArray();
                    Check($"{title} L{level} shows exactly current-level options at {resolution}",
                        rows.Select(row => row.Title).SequenceEqual(expected));
                    Check($"{title} L{level} lock styling follows ownership at {resolution}", rows.All(row =>
                        IsDim(row, "%ChoiceName") == (row.GetNode<Label>("%ChoiceState").Text == "Locked")));
                }
                await OptionCapture($"availability_feats_l{level}");
                screen.ShowBlueprints();
                Check($"weapon blueprints filter by level {level} at {resolution}", ui.Middle.GetChildren().OfType<AssemblyChoice>()
                    .Select(row => row.Title).SequenceEqual(FreeplayEquipment.Blueprints.Where(item => item.Level <= level)
                        .OrderBy(item => !progress.Blueprints.Contains(item.Id)).ThenBy(item => item.Name).Select(item => item.Name)));
                SelectChoice(ui.Left, "Armor");
                Check($"armor blueprints filter by level {level} at {resolution}", ui.Middle.GetChildren().OfType<AssemblyChoice>()
                    .Select(row => row.Title).SequenceEqual(FreeplayEquipment.ArmorBlueprints.Where(item => item.Level <= level)
                        .OrderBy(item => !progress.ArmorBlueprints.Contains(item.Id)).Select(item => item.Name)));
                screen.ShowEquipment("fenwick", FreeplayEquipmentSlot.Armor);
                var equipment = ui.Left.GetChildren().OfType<AssemblyChoice>().ToArray();
                Check($"armor choices filter by level {level} at {resolution}", equipment.Select(row => row.Title).OrderBy(name => name)
                    .SequenceEqual(new[] { "Robes (unarmored)" }.Concat(FreeplayEquipment.ArmorBlueprints
                        .Where(item => item.Level <= level).Select(item => item.Name)).OrderBy(name => name)));
                Check($"armor access and proficiency gates stay dim at level {level} at {resolution}", equipment.All(row =>
                    IsDim(row, "%ChoiceName") == (row.GetNode<Label>("%ChoiceState").Text is "Locked" or "Requires")));
            }
            progress.StartingLevel = 1;
            var lockedCaster = FreeplayRoster.All.First(hero => !progress.Heroes.Contains(hero.Id)
                && hero.Class == "Psychic");
            screen.ShowSpellbook(lockedCaster.Id);
            Check($"locked caster spells stay dim at {resolution}", SpellRows(ui).Length > 0
                && SpellRows(ui).All(row => IsDim(row, "%SpellName") && !row.CanDrag && !row.Disabled));
            await OptionCapture("availability_locked_spells");
            screen.ShowSpellbook("fenwick", 1);
            Check($"owned caster spells stay bright at {resolution}", SpellRows(ui).Length > 0
                && SpellRows(ui).All(row => !IsDim(row, "%SpellName")));
            await OptionCapture("availability_available_spells");
        }
        progress.StartingLevel = initialLevel;
    }

    private static bool IsDim(Button row, string label) => row.GetThemeStylebox("normal") == row.GetThemeStylebox("disabled")
        && row.GetThemeStylebox("pressed") == row.GetThemeStylebox("disabled")
        && row.GetNode<Label>(label).GetThemeColor("font_color") == row.GetThemeColor("font_disabled_color");
}
