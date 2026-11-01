using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SquadAssemblySpike
{
    private async Task CheckLoadoutMenus(FreeplayDirector screen, SquadAssembly ui, HBoxContainer cards, FreeplaySave store)
    {
        var p = screen.Session.Progress;
        p.Blueprints.Add("battle-axe"); p.Blueprints.Add("greatsword"); p.Blueprints.Add("warhammer");
        // The imported slug is battle-axe in PF2e's equipment pack.
        string axe = FreeplayEquipment.Blueprints.First(b => b.Name == "Battle Axe" || b.Name == "Battle Axe (Legacy)" || b.Id == "battle-axe" || b.Id == "battleaxe").Id;
        p.Blueprints.Add(axe);
        screen.ShowCamp();
        Check("spellbook buttons are caster-only", !cards.GetChild<SquadCard>(0).GetNode<Button>("%Spellbook").Visible
            && cards.GetChild<SquadCard>(2).GetNode<Button>("%Spellbook").Visible);
        cards.GetChild<SquadCard>(0).GetNode<Button>("%ArmorPanel").EmitSignal(Button.SignalName.Pressed);
        Check("armor button opens only armor choices", ui.Left.GetChildren().OfType<Button>().Any(b => Caption(b).StartsWith("Leather Armor"))
            && !ui.Left.GetChildren().OfType<Button>().Any(b => Caption(b).StartsWith("L1 ")));
        Check("armor list shows one unlocked choice per proficient tier", ui.Left.GetChildren().OfType<Button>().Any(b => Caption(b).StartsWith("Robes"))
            && FreeplayEquipment.Armors(PresetCharacters.BuildFreeplay(p.BuildFor("player"), 3), p).Select(a => a.ToArmorDefinition().Category).Distinct().Count() == 3
            && FreeplayEquipmentChoices.For(FreeplayRoster.Find("player"), FreeplayEquipmentSlot.Armor,
                PresetCharacters.BuildFreeplay(p.BuildFor("player"), 3), p).Where(choice => !choice.Starter && !p.ArmorBlueprints.Contains(choice.Id)).All(choice => !choice.CanEquip));
        Press(ui.Left.GetChildren().OfType<Button>().First(b => Caption(b).StartsWith("Leather Armor")));
        Check("armor preview does not equip or save", p.BuildFor("player").Armor == store.Load().BuildFor("player").Armor
            && p.BuildFor("player").Armor != "leather-armor");
        ui.Right.GetChildren().OfType<Button>().First(b => Caption(b) == "Equip").EmitSignal(Button.SignalName.Pressed);
        Check("lighter armor persists and reaches character construction", store.Load().BuildFor("player").Armor == "leather-armor"
            && PresetCharacters.BuildFreeplay(p.BuildFor("player"), 3).Equipment.WornArmorDef?.ItemName == "Leather Armor");
        screen.ShowEquipment("fenwick", FreeplayEquipmentSlot.Armor);
        Check("wizard cannot equip heavy armor choices", FreeplayEquipmentChoices.For(FreeplayRoster.Find("fenwick"), FreeplayEquipmentSlot.Armor,
            PresetCharacters.BuildFreeplay(p.BuildFor("fenwick"), 3), p).Where(choice => FreeplayEquipment.ArmorItem(choice.Id)?.ToArmorDefinition().Category == PF2e.Data.ArmorCategory.Heavy).All(choice => !choice.CanEquip));
        screen.ShowCamp(); cards.GetChild<SquadCard>(0).GetNode<Button>("%Weapon").EmitSignal(Button.SignalName.Pressed);
        Check("primary weapon menu excludes armor and feats", ui.GetNode<Label>("%DetailSubtitle").Text.EndsWith("Primary weapon")
            && !ui.Left.GetChildren().OfType<Button>().Any(b => Caption(b).Contains("Leather Armor") || Caption(b).StartsWith("L1 ")));
        await Capture("squad_weapon.png");
        Check("unlocked axe is available by proficiency", ui.Left.GetChildren().OfType<Button>().Any(b => Caption(b).Contains("Battle Axe")));
        string weaponBefore = p.BuildFor("player").Weapon;
        string savedWeaponBefore = store.Load().BuildFor("player").Weapon;
        Press(ui.Left.GetChildren().OfType<Button>().First(b => Caption(b).StartsWith("Greatsword")));
        Check("weapon preview has one selected choice", ui.Left.GetChildren().OfType<Button>().Count(b => b.ButtonPressed) == 1);
        Check("weapon preview does not equip or save", p.BuildFor("player").Weapon == weaponBefore
            && store.Load().BuildFor("player").Weapon == savedWeaponBefore);
        ui.GetNode<Button>("%Back").EmitSignal(Button.SignalName.Pressed);
        Check("cancelled weapon preview retains equipment", p.BuildFor("player").Weapon == weaponBefore && !ui.IsDetail);
        string? offHandBefore = p.BuildFor("player").OffHand;
        string? savedOffHandBefore = store.Load().BuildFor("player").OffHand;
        screen.ShowEquipment("player", FreeplayEquipmentSlot.OffHand, preview: "shield");
        Check("shield preview does not equip or save", p.BuildFor("player").OffHand == offHandBefore
            && store.Load().BuildFor("player").OffHand == savedOffHandBefore
            && ui.Right.GetChildren().OfType<Button>().Any(b => Caption(b) == "Equip"));
        screen.ShowEquipment("player", FreeplayEquipmentSlot.Weapon, preview: "greatsword");
        ui.Right.GetChildren().OfType<Button>().First(b => Caption(b) == "Equip").EmitSignal(Button.SignalName.Pressed);
        screen.ShowEquipment("player", FreeplayEquipmentSlot.OffHand);
        Check("two handed weapon prevents offhand assignment", !ui.Right.GetChildren().OfType<Button>().Any(b => Caption(b) == "Equip" && !b.Disabled)
            && ui.Left.GetChildren().OfType<Label>().Any(l => l.Text == "Both hands occupied"));
        await Capture("squad_two_hands.png");
        p.BuildFor("player").Weapon = "longsword";
        screen.ShowCamp(); cards.GetChild<SquadCard>(2).GetNode<Button>("%Spellbook").EmitSignal(Button.SignalName.Pressed);
        Check("caster button opens spell assignment", ui.GetNode<Label>("%DetailTitle").Text == "Fenwick's spellbook");
        screen.ShowSpellbook("fenwick", 1); await Capture("squad_spellbook.png");
        var build = p.BuildFor("fenwick"); var mage = PresetCharacters.BuildFreeplay(build, 3);
        var before = FreeplaySpellbook.Assigned(mage, 1);
        var change = FreeplaySpellbook.Eligible(mage, 1, 1).First(s => s.SpellId != FreeplaySpellbook.BaseId(before[1]));
        Check("illegal tradition and rank assignments rejected", !FreeplaySpellbook.Assign(build, mage, 1, 1, PresetSpells.HealId)
            && !FreeplaySpellbook.Assign(build, mage, 1, 1, PresetSpells.FireballId));
        screen.ShowSpellbook("fenwick", 1, 1, change.SpellId);
        await Capture("squad_spellbook_preview.png");
        var spellPicksBefore = build.Spells.ToArray();
        var savedSpellPicksBefore = store.Load().BuildFor("fenwick").Spells.ToArray();
        Check("spell preview preserves the build and save", spellPicksBefore.Length == 0 && savedSpellPicksBefore.Length == 0);
        Check("spell preview and target slot each have one selected row", SpellRows(ui).Count(b => b.ButtonPressed) == 1
            && SpellSlots(ui).Count(b => b.ButtonPressed) == 1);
        var firstChoice = SpellRows(ui).First();
        ulong choiceNode = firstChoice.GetInstanceId();
        Press(firstChoice);
        Check("browsing spells keeps the choice list mounted", SpellRows(ui).Any(b => b.GetInstanceId() == choiceNode));
        Check("browsing spells does not change assignments", build.Spells.SequenceEqual(spellPicksBefore)
            && store.Load().BuildFor("fenwick").Spells.SequenceEqual(savedSpellPicksBefore));
        screen.ShowSpellbook("fenwick", 1, 1);
        var targetRow = SpellSlots(ui).First();
        ulong slotNode = targetRow.GetInstanceId();
        Press(targetRow);
        Check("choosing a slot updates its target without remounting slots", SpellSlots(ui).Single(b => b.ButtonPressed).GetInstanceId() == slotNode
            && Descendants<Label>(ui.Middle).Any(label => label.Text.Contains("01")));
        Press(SpellRankTabs(ui)[0]);
        Check("rank navigation selects cantrips without changing assignments", SpellRankTabs(ui).Single(b => b.ButtonPressed).Text == "Cantrips"
            && build.Spells.SequenceEqual(spellPicksBefore) && store.Load().BuildFor("fenwick").Spells.SequenceEqual(savedSpellPicksBefore));
        screen.ShowSpellbook("fenwick", 1, 1, change.SpellId);
        Descendants<Button>(ui.Middle).First(b => !b.Disabled).EmitSignal(Button.SignalName.Pressed);
        build = p.BuildFor("fenwick");
        var rebuilt = PresetCharacters.BuildFreeplay(build, 3);
        Check("assignment changes the chosen preparation only", FreeplaySpellbook.BaseId(FreeplaySpellbook.Assigned(rebuilt, 1)[1]) == change.SpellId
            && FreeplaySpellbook.BaseId(FreeplaySpellbook.Assigned(rebuilt, 1)[0]) == FreeplaySpellbook.BaseId(before[0]));
        Check("spell and armor choices survive save and copy", store.Load().BuildFor("fenwick").Spells.Count == 1
            && build.Copy().Spells.SequenceEqual(build.Spells) && p.BuildFor("player").Copy().Armor == "leather-armor");
        var refreshed = PresetCharacters.BuildFreeplay(build, 3);
        PresetCharacters.RefreshFreeplayCasting(refreshed, build);
        Check("rest retains assigned spells without adding cantrips", FreeplaySpellbook.BaseId(FreeplaySpellbook.Assigned(refreshed, 1)[1]) == change.SpellId
            && refreshed.Spellcasting.Cantrips.Count == rebuilt.Spellcasting.Cantrips.Count);
        foreach (string id in new[] { "flick", "tharr" })
        {
            var b = p.BuildFor(id); var hero = PresetCharacters.BuildFreeplay(b, 3);
            // H1: Core Fear is primal too, so Flick's first rank-1 slot can be the locked bloodline gift; use the first open slot.
            int slot = FreeplaySpellbook.Assigned(hero, 1).FindIndex(s => !WayfarerCasting.IsGift(hero, s));
            var choices = FreeplaySpellbook.Eligible(hero, 1, slot);
            Check($"{id} has spells from its tradition or deity", choices.Count > 0 && choices.All(s => s.Spell.Traditions.Contains(hero.Spellcasting.PrimaryTradition)
                || hero.BuildChoices?.Deity?.GrantedSpells.Any(grant => grant.SpellRank <= 1 && FreeplaySpellbook.BaseId(grant.Spell) == s.SpellId) == true));
            FreeplaySpellbook.Assign(b, hero, 1, slot, choices[0].SpellId);
            var recast = PresetCharacters.BuildFreeplay(b, 3);
            Check($"{id} applies prepared or repertoire assignment", FreeplaySpellbook.BaseId(FreeplaySpellbook.Assigned(recast, 1)[slot]) == choices[0].SpellId);
        }
        var sorcerer = PresetCharacters.BuildFreeplay(p.BuildFor("flick"), 3);
        GD.Print($"[Spellbook pool] sorcerer rank 2: {string.Join(", ", FreeplaySpellbook.Assigned(sorcerer, 2).Select(FreeplaySpellbook.BaseId))}");
        GD.Print($"[Spellbook pool] cantrips: wizard {rebuilt.Spellcasting.Cantrips.Count}/{rebuilt.Spellcasting.CantripCapacity}, sorcerer {sorcerer.Spellcasting.Cantrips.Count}/{sorcerer.Spellcasting.CantripCapacity}");
        var repertoire = FreeplaySpellbook.Assigned(sorcerer, 2);
        int repertoirePool = repertoire.Select(FreeplaySpellbook.BaseId)
            .Concat(FreeplaySpellbook.Eligible(sorcerer, 2, 0).Select(s => s.SpellId)).Distinct().Count();
        Check("sorcerer fills rank two repertoire from supported spells", repertoire.Count == System.Math.Min(sorcerer.Spellcasting.GetMaxSlots(2), repertoirePool)
            && repertoire.All(s => s.Spell.Traditions.Contains(sorcerer.Spellcasting.PrimaryTradition))
            && repertoire.Select(FreeplaySpellbook.BaseId).Distinct().Count() == repertoire.Count);
        // H1: Core Fear is primal and Blazing Bolt replaces Scorching Ray at rank 2, so they fill the open rank-2 slots
        // ahead of Heal; Breathe Fire is Flick's rank-1 bloodline gift. The rank-2 gift must still be there.
        Check("sorcerer keeps its bloodline gift in the rank two repertoire", repertoire.Any(s => WayfarerCasting.IsGift(sorcerer, s)));
        foreach (var casterWithPool in new[] { rebuilt, sorcerer })
        {
            // A sorcerer's bloodline gift cantrip sits outside cantrip capacity.
            var cantrips = FreeplaySpellbook.Assigned(casterWithPool, 0).Where(s => !WayfarerCasting.IsGift(casterWithPool, s)).ToList();
            int pool = cantrips.Select(FreeplaySpellbook.BaseId)
                .Concat(FreeplaySpellbook.Eligible(casterWithPool, 0, 0).Select(s => s.SpellId)).Distinct().Count();
            GD.Print($"[Spellbook pool] {casterWithPool.Name}: {cantrips.Count} assigned, {pool} supported, {casterWithPool.Spellcasting.CantripCapacity} slots");
            Check($"{casterWithPool.Name} fills cantrips up to supported pool", cantrips.Count == System.Math.Min(pool, casterWithPool.Spellcasting.CantripCapacity)
                && cantrips.Select(FreeplaySpellbook.BaseId).Distinct().Count() == cantrips.Count);
        }
        // Move a spell between slots through a spare choice. Restoring picks one by one would reject the move as a duplicate.
        var rearranged = new FreeplayBuild { HeroId = "fenwick" };
        var original = PresetCharacters.BuildFreeplay(rearranged, 3);
        string movedId = FreeplaySpellbook.BaseId(original.Spellcasting.Cantrips[0]);
        var spare = FreeplaySpellbook.Eligible(original, 0, 0).First(s => original.Spellcasting.Cantrips.All(c => FreeplaySpellbook.BaseId(c) != s.SpellId));
        FreeplaySpellbook.Assign(rearranged, original, 0, 0, spare.SpellId);
        original = PresetCharacters.BuildFreeplay(rearranged, 3);
        FreeplaySpellbook.Assign(rearranged, original, 0, 1, movedId);
        original = PresetCharacters.BuildFreeplay(rearranged, 3);
        Check("cantrip assignments restore together without false duplicate rejection", FreeplaySpellbook.BaseId(original.Spellcasting.Cantrips[0]) == spare.SpellId
            && FreeplaySpellbook.BaseId(original.Spellcasting.Cantrips[1]) == movedId);
        var expedition = new FreeplayProgress { StartingLevel = 3 };
        expedition.Builds["fenwick"] = build.Copy(); expedition.Builds["player"] = p.BuildFor("player").Copy();
        var run = new FreeplaySession(expedition, screen.Session.Rules); run.Start(1951);
        var caster = run.Heroes.First(h => h.Id == "fenwick");
        caster.Spellcasting.ConsumePreparedSpell(FreeplaySpellbook.Assigned(caster, 1)[1]); run.Capture();
        var runStore = new FreeplaySave(ProjectSettings.GlobalizePath(SavePath) + ".loadouts"); runStore.Write(expedition);
        var resumed = new FreeplaySession(runStore.Load(), screen.Session.Rules);
        Check("run reload preserves spent custom preparations", FreeplaySpellbook.Assigned(resumed.Heroes.First(h => h.Id == "fenwick"), 1).Count == before.Count - 1);
        resumed.Rest(false);
        Check("rest restores custom assignments and armor inside a run", FreeplaySpellbook.BaseId(FreeplaySpellbook.Assigned(resumed.Heroes.First(h => h.Id == "fenwick"), 1)[1]) == change.SpellId
            && resumed.Heroes.First(h => h.Id == "player").Equipment.WornArmorDef?.ItemName == "Leather Armor");
        screen.Save();
    }
}
