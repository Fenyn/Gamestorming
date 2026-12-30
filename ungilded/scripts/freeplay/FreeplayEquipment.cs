using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Import;
using PF2e.Data;

namespace Ungilded.Freeplay;

public sealed record FreeplayBlueprint(string Id, string Name, string Weapon, string[] Classes, int Level = 1);
public sealed record FreeplayArmorBlueprint(string Id, string Name, ArmorCategory Tier, int Level);
public enum FreeplayEquipmentSlot { Weapon, Armor, OffHand }

public static class FreeplayEquipment
{
    public static bool IsShieldAttachment(string id) => id is "shield-boss" or "shield-spikes";
    public static bool IsShieldSelection(string id) => id == "shield" || IsShieldAttachment(id) || ShieldItem(id) != null;
    public static string ShieldSelectionName(string id) => id == "shield-boss" ? "Shield + boss" : id == "shield-spikes" ? "Shield + spikes" : ShieldItem(id)?.Name ?? "Shield";
    public static string Id(ImportedEquipment item) => item.Slug ?? item.BaseItem;
    private static readonly string[] StarterArmorIds = ["leather-armor", "hide-armor", "splint-mail"];
    public static string ArmorId(FreeplayBuild build)
    {
        if (build.Armor != null) return build.Armor;
        var hero = FreeplayRoster.Find(build.HeroId);
        if (string.IsNullOrEmpty(hero.Armor)) return "";
        var original = (ArmorItem(hero.Armor) ?? GameDataLoader.FindEquipment(hero.Armor))?.ToArmorDefinition();
        if (original == null) return "";
        return StarterArmorIds.Select(ArmorItem).FirstOrDefault(item =>
            item?.ToArmorDefinition().Category == original.Category) is { } starter ? Id(starter) : "";
    }
    public static IReadOnlyList<string> StarterArmors => StarterArmorIds;
    public static string OffHandId(FreeplayBuild build)
    {
        var hero = FreeplayRoster.Find(build.HeroId);
        return build.OffHand ?? FreeplayLights.DefaultOffHand(hero);
    }
    public static string OffHandName(string id) => string.IsNullOrEmpty(id) ? "Free hand"
        : id == FreeplaySymbols.SelectionId ? "Religious symbol" : IsShieldSelection(id) ? ShieldSelectionName(id) : FreeplayLights.IsLight(id) ? FreeplayLights.Name(id) : Presets.RosterFeats.Name(id);
    public static bool IsBarding(ImportedEquipment item) => item.ArmorCategory?.EndsWith("-barding", StringComparison.OrdinalIgnoreCase) == true;
    private static IEnumerable<ImportedEquipment> BasicArmors => GameDataLoader.Equipment
        .Where(e => !string.IsNullOrEmpty(Id(e)) && e.IsArmor && !IsBarding(e) && e.Rarity == "common" && e.PotencyRune == 0 && e.ResilientRune == 0
            && e.PropertyRunes.Count == 0 && string.IsNullOrEmpty(e.MaterialType) && !e.Traits.Contains("magical"))
        .DistinctBy(Id);
    /// <summary>The common shields without magic. Only trips from home find them.</summary>
    public static IEnumerable<ImportedEquipment> ShieldItems => GameDataLoader.Equipment
        .Where(e => e.IsShield && !string.IsNullOrEmpty(Id(e)) && e.Rarity == "common" && e.PropertyRunes.Count == 0 && string.IsNullOrEmpty(e.MaterialType) && !e.Traits.Contains("magical"))
        .DistinctBy(Id);
    public static ImportedEquipment? ShieldItem(string id) => id.Length == 0 ? null : ShieldItems.FirstOrDefault(item => Id(item) == id);
    public static IReadOnlyList<FreeplayArmorBlueprint> ArmorBlueprints => BasicArmors
        .Select(e => new FreeplayArmorBlueprint(Id(e), e.Name, e.ToArmorDefinition().Category, e.Level))
        .OrderBy(a => a.Tier).ThenBy(a => a.Level).ThenBy(a => a.Name).ToArray();
    public static ImportedEquipment? ArmorItem(string id) => BasicArmors.FirstOrDefault(item => Id(item) == id);
    public static IEnumerable<ImportedEquipment> Armors(PF2eCharacter hero, FreeplayProgress progress) => BasicArmors
        .Where(e => progress.ArmorBlueprints.Contains(Id(e)) && e.Level <= progress.LevelOf(hero.Id))
        .Where(e => ArmorProficiency(hero, e.ToArmorDefinition().Category) >= ProficiencyLevel.Trained)
        .OrderBy(e => e.AcBonus).ThenBy(e => e.Name);
    public static ProficiencyLevel ArmorProficiency(PF2eCharacter hero, ArmorCategory category)
    {
        var proficiency = hero.Stats.CharacterClass.GetArmorProficiency(category, hero.Stats.Level);
        var context = new PF2e.RuleEvents.Contexts.ArmorProficiencyContext
        { Category = category, BaseProficiency = proficiency, EffectiveProficiency = proficiency, CharacterLevel = hero.Stats.Level, CharacterClass = hero.Stats.CharacterClass };
        foreach (var feature in hero.Features.ActiveFeatures) feature.ApplyPassiveArmorProficiencyModifier(context);
        return context.EffectiveProficiency;
    }
    private static readonly IReadOnlyList<FreeplayBlueprint> SeedBlueprints = new FreeplayBlueprint[]
    {
        new("greatsword", "Greatsword", "greatsword", ["Fighter", "Barbarian", "Champion", "Ranger", "Magus"]),
        new("warhammer", "Warhammer", "warhammer", ["Fighter", "Barbarian", "Champion", "Cleric"]),
        new("shortbow", "Shortbow", "shortbow", ["Fighter", "Rogue", "Ranger", "Bard"]),
        new("spear", "Spear", "spear", ["Fighter", "Barbarian", "Cleric", "Druid", "Sorcerer"]),
        new("shortsword", "Shortsword", "shortsword", ["Fighter", "Rogue", "Ranger", "Swashbuckler"]),
        new("dagger", "Dagger", "dagger", ["Wizard", "Sorcerer", "Witch", "Psychic", "Oracle", "Summoner"]),
    };
    public static IReadOnlyList<FreeplayBlueprint> Blueprints => SeedBlueprints.Concat(GameDataLoader.Equipment
        .Where(e => !string.IsNullOrEmpty(Id(e)) && e.IsWeapon && e.Level == 0 && e.Rarity == "common" && e.PotencyRune == 0 && e.StrikingRune == 0
            && e.PropertyRunes.Count == 0 && string.IsNullOrEmpty(e.MaterialType) && !e.Traits.Contains("magical"))
        .Select(e => new FreeplayBlueprint(Id(e), e.Name, Id(e), [])))
        .DistinctBy(b => b.Id).ToArray();
    public static bool Proficient(PF2eCharacter hero, string id)
    {
        var weapon = GameDataLoader.FindEquipment(id)?.ToWeaponDefinition();
        return weapon != null && PF2e.Utilities.WeaponAttackCalculator.ResolveWeaponProficiency(
            hero.Stats.CharacterClass, hero.Stats.Level, new PF2e.Equipment.WeaponInstance(weapon),
            favoredWeapon: PF2e.Utilities.FavoredWeaponRules.ForWeapon(hero, weapon), features: hero.Features)
            >= ProficiencyLevel.Trained;
    }
    public static IEnumerable<FreeplayBlueprint> Available(FreeplayHero hero, FreeplayProgress progress)
    {
        int level = progress.LevelOf(hero.Id);
        var character = Presets.PresetCharacters.BuildFreeplay(progress.PreviewBuild(hero.Id), level);
        return Blueprints.Where(b => !IsShieldAttachment(b.Weapon) && b.Level <= level && progress.Blueprints.Contains(b.Id) && Proficient(character, b.Weapon));
    }
    public static void Equip(PF2eCharacter hero, string slug)
    {
        var def = GameDataLoader.FindEquipment(slug)?.ToWeaponDefinition()
            ?? throw new InvalidOperationException($"Missing equipment: {slug}");
        if (IsShieldAttachment(slug))
        {
            if (hero.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands)
                throw new InvalidOperationException("A shield attachment requires one free hand.");
            hero.Equipment.StowOffHand(); hero.Equipment.StowShield(hero);
            if (hero.Equipment.EquippedShield == null)
                hero.Equipment.Shield.SetEquippedShield(GameDataLoader.FindEquipment("wooden-shield")!.ToShieldDefinition());
            var shield = hero.Equipment.EquippedShield ?? throw new InvalidOperationException("No shield is equipped.");
            shield.SetWeaponAttachment(new PF2e.Equipment.WeaponInstance(def));
            if (!hero.Equipment.DrawShield()) throw new InvalidOperationException("Could not draw the shield.");
            return;
        }
        hero.Equipment.StowMainHand();
        if (def.Hands == HandRequirement.TwoHands)
        { hero.Equipment.StowOffHand(); hero.Equipment.StowShield(hero); }
        if (!hero.Equipment.DrawMainHand(def)) throw new InvalidOperationException($"Could not equip {slug}.");
    }
}
