using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckOptionCamp(FreeplayDirector screen, SquadAssembly ui, FreeplaySave store)
    {
        var progress = screen.Session.Progress;
        foreach (var resolution in DetailResolutions)
        {
            GetWindow().Size = resolution; progress.Points = 0;
            var locked = FreeplayRoster.All.First(hero => hero.Id != "aldric" && !progress.Heroes.Contains(hero.Id));
            screen.Save(); string save = SpellSave(); int builds = progress.Builds.Count;
            screen.ShowRoster();
            Press(ui.Left.GetChildren().OfType<Button>().First(row => Descendants<Label>(row).Any(label => label.Text == locked.Name)));
            await OptionCapture("roster_locked_unaffordable");
            Check($"locked roster inspection preserves builds save and points at {resolution}", progress.Builds.Count == builds
                && save == SpellSave() && progress.Points == 0 && !progress.Heroes.Contains(locked.Id));
            CheckGatesAboveFold(ui.Right, resolution, "Locked", $"{screen.HeroCost} points");
            var acquire = Descendants<Button>(ui.Right).Single(button => button.Text.StartsWith("Unlock /"));
            await ClickControl(acquire);
            Check($"disabled hero purchase is harmless at {resolution}", acquire.Disabled && progress.Points == 0
                && !progress.Heroes.Contains(locked.Id) && save == SpellSave());
            progress.Points = screen.HeroCost; screen.ShowRoster();
            await WaitSeconds(.1f);
            acquire = Descendants<Button>(ui.Right).Single(button => button.Text.StartsWith("Unlock /"));
            await ClickControl(acquire);
            Check($"hero purchase saves and refreshes its availability at {resolution}", progress.Heroes.Contains(locked.Id) && progress.Points == 0
                && store.Load().Heroes.Contains(locked.Id) && Descendants<Button>(ui.Right).Any(button => button.Text == "Edit loadout"));
            await OptionCapture("roster_unlocked");

            progress.Unlocked.Remove("diehard"); progress.Points = 0; screen.Save(); save = SpellSave();
            SelectUnlock(screen, ui, "General feats", "Diehard");
            await OptionCapture("feat_unaffordable");
            CheckGatesAboveFold(ui.Right, resolution, "Locked", $"{screen.FeatCost} points", "Level 1+");
            acquire = Descendants<Button>(ui.Right).Single(button => button.Text.StartsWith("Unlock /"));
            await ClickControl(acquire);
            Check($"disabled feat acquisition preserves save at {resolution}", acquire.Disabled && progress.Points == 0
                && !progress.Unlocked.Contains("diehard") && save == SpellSave());
            progress.Points = screen.FeatCost; SelectUnlock(screen, ui, "General feats", "Diehard"); await WaitSeconds(.1f);
            await ClickControl(Descendants<Button>(ui.Right).Single(button => button.Text.StartsWith("Unlock /")));
            Check($"feat purchase charges and refreshes unlocked state at {resolution}", progress.Points == 0 && progress.Unlocked.Contains("diehard")
                && store.Load().Unlocked.Contains("diehard") && PanelText(ui.Right).Contains("Unlocked"));

            int startingLevel = progress.StartingLevel;
            progress.StartingLevel = 4;
            SelectUnlock(screen, ui, "Free archetypes", "Inspiring Marshal Stance");
            await OptionCapture("archetype_wild_boss");
            CheckGatesAboveFold(ui.Right, resolution, "Defeat the Wild boss", "Level 4+", "Marshal Dedication", "Trained Diplomacy");
            Check($"boss feat acquisition stays disabled at {resolution}", Descendants<Button>(ui.Right).Single(button => button.Text == "Boss reward").Disabled);
            await ClickControl(Descendants<Button>(ui.Right).Single(button => button.Text == "View achievement"));
            await OptionCapture("achievement_boss_link");
            CheckGatesAboveFold(ui.Right, resolution, "Defeat the Wild boss", "Inspiring Marshal Stance", "0 / 1");
            await ClickControl(Descendants<Button>(ui.Right).Single(button => button.Text == "View feats"));
            Check($"achievement reward link selects its authored feat at {resolution}", Descendants<Label>(ui.Right).Any(label => label.Text == "Inspiring Marshal Stance"));
            SelectUnlock(screen, ui, "Free archetypes", "Medic Dedication");
            await OptionCapture("archetype_medic_unaffordable");
            CheckGatesAboveFold(ui.Right, resolution, $"{screen.FeatCost} points", "Level 2+", "Battle Medicine", "Trained Medicine");
            progress.StartingLevel = startingLevel;

            OpenBuildChoices(screen, ui, "player", 1, FreeplayOptions.Class);
            var rows = Descendants<AssemblyChoice>(ui.Left).ToArray();
            var expected = FreeplayOptions.All.Where(option => option.Slot == FreeplayOptions.Class
                && option.Level <= 1 && (option.Heroes.Length == 0 || option.Heroes.Contains("player")))
                .Select(option => option.Name).OrderBy(name => name);
            Check($"level 1 slot shows exactly its level-appropriate feats at {resolution}",
                rows.Select(row => row.Title).OrderBy(name => name).SequenceEqual(expected));
            var lockedRow = rows.First(row => row.GetNode<Label>("%ChoiceState").Text == "Locked");
            var availableRow = rows.First(row => row.GetNode<Label>("%ChoiceState").Text == "Available");
            SelectChoice(ui.Left, lockedRow.Title);
            await OptionCapture("build_locked_feat");
            Check($"locked feat stays dark when selected at {resolution}",
                lockedRow.GetThemeStylebox("normal") == lockedRow.GetThemeStylebox("disabled")
                && lockedRow.GetThemeStylebox("pressed") == lockedRow.GetThemeStylebox("disabled")
                && lockedRow.GetNode<Label>("%ChoiceName").GetThemeColor("font_color") == lockedRow.GetThemeColor("font_disabled_color")
                && availableRow.GetNode<Label>("%ChoiceName").GetThemeColor("font_color") == availableRow.GetThemeColor("font_color"));
            screen.Save(); save = SpellSave();
            var assign = Descendants<Button>(ui.Right).Single(button => button.Text == "Assign"); await ClickControl(assign);
            Check($"locked feat remains inspectable but cannot assign at {resolution}", assign.Disabled && save == SpellSave());
            OpenBuildChoices(screen, ui, "player", 2, FreeplayOptions.Archetype); SelectChoice(ui.Left, "Medic Dedication");
            await OptionCapture("build_medic_prerequisites");
            CheckGatesAboveFold(ui.Right, resolution, "Battle Medicine", "Trained Medicine", "Unavailable");

            screen.ShowEquipment("player", FreeplayEquipmentSlot.Weapon, preview: "greatsword");
            await OptionCapture("equipment_locked_weapon");
            CheckGatesAboveFold(ui.Right, resolution, "Random treasure or boss reward", "Unavailable");
            Check($"locked blueprint cannot equip at {resolution}", Descendants<Button>(ui.Right).Single(button => button.Text == "Equip").Disabled);
            screen.ShowEquipment("fenwick", FreeplayEquipmentSlot.Armor, preview: "splint-mail");
            await OptionCapture("equipment_untrained_armor");
            Check($"untrained armor remains inspectable with equip disabled at {resolution}", PanelText(ui.Right).Contains("Trained")
                && Descendants<Button>(ui.Right).Single(button => button.Text == "Equip").Disabled);
            screen.ShowBlueprints(); SelectChoice(ui.Middle, "Greatsword");
            await OptionCapture("blueprint_locked");
            CheckGatesAboveFold(ui.Right, resolution, "Random treasure or boss reward", "Starting equipment");
            SelectChoice(ui.Left, "Armor"); SelectChoice(ui.Middle, "Splint Mail");
            await OptionCapture("blueprint_unlocked");
            CheckGatesAboveFold(ui.Right, resolution, "Unlocked", "Starting equipment");
            screen.ShowAchievements("ten-victories");
            await OptionCapture("achievements_victory_progress");
            CheckGatesAboveFold(ui.Right, resolution, "0 / 10", "Win 10 battles", "Champion");
            await ClickControl(Descendants<Button>(ui.Right).Single(button => button.Text == "View character"));
            await OptionCapture("achievement_character_link");
            Check($"achievement character link selects Champion without buying at {resolution}", PanelText(ui.Right).Contains("Champion")
                && !progress.Heroes.Contains("aldric"));
            screen.ShowSpellbook("fenwick", 1); await WaitSeconds(.1f);
            CheckSpellRankBounds(ui, resolution); CheckSpellBarBounds(ui, resolution);
            screen.ShowCharacterFeats("fenwick");
            Check($"leaving spellbook restores option menus at {resolution}", !ui.SpellRanks.Visible && !ui.SlotBar.Visible);
        }
    }

    private async Task CheckLockedCharacterPreview(FreeplayDirector screen, SquadAssembly ui)
    {
        var progress = screen.Session.Progress;
        var locked = FreeplayRoster.All.First(entry => !progress.Heroes.Contains(entry.Id)
            && Ungilded.Presets.PresetCharacters.BuildFreeplay(progress.PreviewBuild(entry.Id), progress.StartingLevel).Spellcasting != null);
        screen.Save(); string save = SpellSave(); int builds = progress.Builds.Count;
        screen.ShowCharacterFeats(locked.Id);
        var slot = FreeplayOptions.Slots(locked.Id, progress.StartingLevel).First();
        OpenBuildChoices(screen, ui, locked.Id, slot.Level, slot.Kind);
        Check("locked character feat preview has no legal assignment action", !Descendants<Button>(ui.Right).Any(button => button.Text == "Assign" && !button.Disabled));
        screen.ShowSpellbook(locked.Id, 1); await WaitSeconds(.2f);
        var preview = Descendants<SpellbookPreview>(ui.Middle).Single();
        Check("locked caster spellbook cannot arm assignment or native drags", (!preview.Assign.IsVisibleInTree() || preview.Assign.Disabled)
            && SpellRows(ui).All(row => !row.CanDrag));
        await ClickControl(preview.Assign);
        Check("locked character loadout feat and spellbook previews preserve all builds and save", progress.Builds.Count == builds
            && !progress.Builds.ContainsKey(locked.Id) && save == SpellSave());
    }

    private static string PanelText(Node panel) => string.Join("\n", Descendants<Label>(panel).Where(label => label.IsVisibleInTree()).Select(label => label.Text));
    private void CheckGatesAboveFold(Control panel, Vector2I resolution, params string[] facts)
    {
        var bounds = panel.GetParent<ScrollContainer>().GetGlobalRect().Grow(1);
        var labels = Descendants<Label>(panel).Where(label => label.IsVisibleInTree()).ToArray();
        Check($"{string.Join(" / ", facts)} visible above fold at {resolution}", facts.All(fact => labels.Any(label =>
            label.Text.Contains(fact) && bounds.Encloses(label.GetGlobalRect()))));
    }
    private static void SelectChoice(Node panel, string title) => Press(Descendants<AssemblyChoice>(panel).First(row => row.Title == title));
    private static void SelectUnlock(FreeplayDirector screen, SquadAssembly ui, string category, string title)
    { screen.ShowUnlocks(); SelectChoice(ui.Left, category); SelectChoice(ui.Middle, title); }
    private static void OpenBuildChoices(FreeplayDirector screen, SquadAssembly ui, string hero, int level, string kind)
    {
        screen.ShowCharacterFeats(hero);
        Press(Descendants<AssemblyChoice>(ui.Left).Single(row => row.GetNode<Label>("%ChoiceContext").Text == $"L{level} {kind}"));
        Press(Descendants<Button>(ui.Right).Single(button => button.Text is "Choose feat" or "Change feat"));
    }
}
