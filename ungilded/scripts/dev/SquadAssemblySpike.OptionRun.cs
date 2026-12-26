using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Import;
using Ungilded.Freeplay;
using Ungilded.Presets;
using Ungilded.UI;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckOptionRun(FreeplayDirector screen, SquadAssembly ui, FreeplaySave store)
    {
        // The victory notices below stand on the route's screen.
        var dungeon = screen.Dungeon; screen.Dungeon = null;
        screen.Embark(); screen.Dungeon = dungeon;
        var session = screen.Session; var run = session.Run; var progress = session.Progress;
        var left = screen.GetNode<Control>("%LeftRows"); var middle = screen.GetNode<Control>("%MiddleRows"); var right = screen.GetNode<Control>("%RightRows");
        foreach (var resolution in DetailResolutions)
        {
            GetWindow().Size = resolution;
            var player = session.Heroes.Single(hero => hero.Id == "player");
            FreeplayEquipment.Equip(player, "longsword"); run.Party.Single(build => build.HeroId == "player").Weapon = "longsword";
            run.Current = new(8801, FreeplayNodeKind.Merchant, 1, "forest", ""); run.CurrentResolved = true; run.Gold = 0;
            screen.Save(); string save = SpellSave(); int points = progress.Points, potions = run.Potions;
            screen.ShowRun(); CheckSectionOrder(middle, "%ChoiceState", resolution); await OptionCapture("shop_unaffordable");
            CheckGatesAboveFold(right, resolution, "This expedition", $"{screen.PotionCost} gold");
            var buy = Descendants<Button>(right).Single(button => button.Text.StartsWith("Buy /")); await ClickControl(buy);
            Check($"disabled shop purchase preserves economy save at {resolution}", buy.Disabled && run.Gold == 0 && run.Potions == potions
                && progress.Points == points && save == SpellSave());
            run.Gold = screen.PotionCost; screen.ShowRun(); await WaitSeconds(.1f);
            await ClickControl(Descendants<Button>(right).Single(button => button.Text.StartsWith("Buy /")));
            Check($"shop purchase saves exact cost and refreshes deficit at {resolution}", run.Gold == 0 && run.Potions == potions + 1
                && store.Load().Run!.Potions == run.Potions && progress.Points == points && PanelText(right).Contains("Shortfall"));
            run.Gold = 100; screen.ShowRun(); SelectChoice(left, "Aldric"); SelectChoice(middle, "+1 potency"); await WaitSeconds(.1f);
            await ClickControl(Descendants<Button>(right).Single(button => button.Text.StartsWith("Buy /")));
            await OptionCapture("shop_rune_level_gate");
            Check($"rune upgrades above party level are hidden at {resolution}", player.Equipment.MainHandWeapon.PotencyBonus == 1
                && !Descendants<AssemblyChoice>(middle).Any(row => row.Title == "Striking"));
            SelectChoice(middle, "Longsword"); await WaitSeconds(.1f); int gold = run.Gold; save = SpellSave();
            var equipped = Descendants<Button>(right).Single(button => button.Text == "Equipped"); await ClickControl(equipped);
            Check($"equipped weapon cannot charge gold or erase its rune at {resolution}", equipped.Disabled && run.Gold == gold
                && player.Equipment.MainHandWeapon.PotencyBonus == 1 && save == SpellSave());
            SelectChoice(middle, "Greatsword"); await WaitSeconds(.1f); int blueprints = progress.Blueprints.Count;
            CheckSectionOrder(middle, "%ChoiceState", resolution);
            await ClickControl(Descendants<Button>(right).Single(button => button.Text.StartsWith("Buy /")));
            Check($"run weapon purchase changes only run equipment and gold at {resolution}", run.Gold == gold - screen.WeaponCost
                && run.Party.Single(build => build.HeroId == "player").Weapon == "greatsword"
                && progress.Blueprints.Count == blueprints && progress.Points == points);
            SelectChoice(middle, "Off-hand dagger"); await OptionCapture("shop_two_hands");
            CheckGatesAboveFold(right, resolution, "One free hand");
            Check($"two-handed shop requirement blocks off-hand purchase at {resolution}", Descendants<Button>(right).Single(button => button.Text.StartsWith("Buy /" )).Disabled);
            SelectChoice(left, "Fenwick"); SelectChoice(middle, "Greatsword"); await OptionCapture("shop_weapon_proficiency");
            CheckGatesAboveFold(right, resolution, "Trained with Greatsword");
            Check($"untrained shop weapon stays inspectable with buy disabled at {resolution}", Descendants<Button>(right).Single(button => button.Text.StartsWith("Buy /" )).Disabled);

            run.Current = new(8802, FreeplayNodeKind.Retraining, 1, "forest", ""); screen.ShowRun();
            CheckSectionOrder(middle, "%ChoiceState", resolution);
            var build = run.Party.First(b => b.HeroId == "player"); var oldPick = build.Picks.Last();
            var candidate = build.Copy(); candidate.Picks.RemoveAt(candidate.Picks.Count - 1);
            var option = OptionEligibilityBaseline.Eligible(candidate, new(oldPick.Level, oldPick.Slot), PresetCharacters.BuildFreeplay(candidate, oldPick.Level))
                .First(choice => choice.Id != oldPick.Option);
            progress.Unlocked.Remove(option.Id); screen.Save(); save = SpellSave();
            SelectChoice(middle, option.Name); await OptionCapture("retraining_account_locked");
            CheckGatesAboveFold(right, resolution, "This expedition", "Available", "Locked");
            Check($"retraining inspection does not save or change the pick at {resolution}", save == SpellSave() && build.Picks.Last() == oldPick);
            await ClickControl(Descendants<Button>(right).Single(button => button.Text == "Retrain"));
            Check($"run retraining saves an account-locked feat and consumes its node at {resolution}", run.Current == null
                && build.Picks.Last().Option == option.Id && !progress.Unlocked.Contains(option.Id)
                && store.Load().Run!.Party.First(b => b.HeroId == "player").Picks.Last().Option == option.Id);
        }
        GetWindow().Size = DetailResolutions[0]; progress.Victories = 9;
        progress.Achievements.Remove("ten-victories"); progress.Achievements.Remove("boss-wild"); progress.Heroes.Add("aldric");
        run.Current = new(8803, FreeplayNodeKind.Boss, 1, "forest", "wild"); run.CurrentResolved = false;
        session.ResolveCombat(true); screen.ShowRun(); await OptionCapture("achievement_victory_notice");
        var notice = screen.GetNode<Label>("%Notice");
        Check("simultaneous boss and tenth-victory notice states both achievements without a false new Champion unlock",
            notice.Text.Contains("Iron boss") == false && notice.Text.Contains("Wild boss") && notice.Text.Contains("Ten victories")
            && !notice.Text.Contains("Champion unlocked"));
        Check("achievement victory notice wraps inside the 720p screen", GetViewport().GetVisibleRect().Encloses(notice.GetGlobalRect())
            && !notice.ClipText && notice.GetVisibleLineCount() == notice.GetLineCount());
        string eventText = notice.Text; session.ResolveCombat(true); screen.ShowRun();
        Check("repeated resolve does not append another achievement notice", screen.GetNode<Label>("%Notice").Text == eventText);
        screen.ShowAchievements("ten-victories"); await OptionCapture("achievement_earned");
        CheckGatesAboveFold(ui.Right, DetailResolutions[0], "Earned", "10 / 10", "Champion");
    }

    private void CheckEquipmentPreviewData(FreeplayDirector screen, SquadAssembly ui)
    {
        int initialLevel = screen.Session.Progress.StartingLevel;
        screen.Session.Progress.StartingLevel = screen.MaximumLevel;
        var failures = new System.Collections.Generic.List<string>();
        foreach (var blueprint in FreeplayEquipment.ArmorBlueprints)
        {
            var imported = GameDataLoader.Equipment.First(item => item.IsArmor && FreeplayEquipment.Id(item) == blueprint.Id);
            var expected = imported.ToArmorDefinition(); screen.ShowEquipment("fenwick", FreeplayEquipmentSlot.Armor, preview: blueprint.Id);
            var fields = Descendants<DetailFieldRow>(ui.Right).ToArray();
            bool FieldIs(string key, string value) => fields.Any(row => row.GetNode<Label>("%FieldLabel").Text == key
                && row.GetNode<Label>("%FieldValue").Text == value);
            if (!FieldIs("AC bonus", $"+{expected.ACBonus}") || !FieldIs("Dexterity cap", $"+{expected.DexCap}")
                || !FieldIs("Strength modifier", $"{expected.StrengthModRequired:+0;-0;0}")
                || !FieldIs("Check penalty", expected.CheckPenalty.ToString()) || !FieldIs("Speed penalty", $"{expected.SpeedPenalty} ft")
                || expected.Category.ToString() != "Unarmored" && PanelText(ui.Right).Contains("Unarmored")) failures.Add(blueprint.Id);
        }
        Check($"every authored armor preview matches canonical AC and Dexterity ({string.Join(", ", failures.Take(8))})", failures.Count == 0);
        screen.ShowEquipment("fenwick", FreeplayEquipmentSlot.Armor, preview: "");
        Check("only empty armor selection presents unarmored AC zero", PanelText(ui.Right).Contains("Unarmored") && PanelText(ui.Right).Contains("+0"));
        failures.Clear();
        foreach (var blueprint in FreeplayEquipment.Blueprints.Take(6).Concat(FreeplayEquipment.Blueprints
            .Where(item => GameDataLoader.FindEquipment(item.Weapon) == null).Take(2)).DistinctBy(item => item.Id))
        {
            screen.ShowEquipment("fenwick", FreeplayEquipmentSlot.Weapon, preview: blueprint.Id);
            if (!Descendants<DetailFieldRow>(ui.Right).Any(row => row.GetNode<Label>("%FieldLabel").Text == "Damage")) failures.Add(blueprint.Id);
        }
        Check($"authored seed and non-dictionary weapons show damage rather than a free-hand fallback ({string.Join(", ", failures.Take(8))})", failures.Count == 0);
        screen.Session.Progress.StartingLevel = initialLevel;
        var equipped = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "player", Weapon = "longsword", Armor = "splint-mail" }, 3);
        var splint = GameDataLoader.Equipment.First(item => item.IsArmor && FreeplayEquipment.Id(item) == "splint-mail").ToArmorDefinition();
        Check("owned proficient Splint Mail reaches character equipment with its real armor stats", equipped.Equipment.WornArmorDef is { } actual
            && actual.ACBonus == splint.ACBonus && actual.DexCap == splint.DexCap && actual.Category == splint.Category
            && actual.ACBonus == 5);
        Check("Fighter and Champion default medium armor maps to an equipped starter hide armor", new[] { "player", "aldric" }.All(id =>
        {
            var build = new FreeplayBuild { HeroId = id, Weapon = "longsword" };
            return FreeplayEquipment.ArmorId(build) == "hide-armor"
                && PresetCharacters.BuildFreeplay(build, 3).Equipment.WornArmorDef?.ItemName == "Hide Armor";
        }));
    }
}
