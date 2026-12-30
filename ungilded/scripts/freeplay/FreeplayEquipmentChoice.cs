using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Import;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public sealed record FreeplayEquipmentChoice(string Id, string Name, FreeplayAccess Access,
    bool Starter, IReadOnlyList<string> Missing)
{
    public bool CanEquip => (Starter || Access.Owned) && Missing.Count == 0;
    public string State => !Starter && !Access.Owned ? "Locked" : Missing.Count > 0 ? "Requires" : "Available";
}

/// <summary>Starting equipment at the current level retains its non-level assignment gates.</summary>
public static class FreeplayEquipmentChoices
{
    public static IReadOnlyList<FreeplayEquipmentChoice> For(FreeplayHero hero, FreeplayEquipmentSlot slot,
        PF2eCharacter character, FreeplayProgress progress)
    {
        var choices = new List<FreeplayEquipmentChoice>();
        bool occupied = slot == FreeplayEquipmentSlot.OffHand
            && character.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands;
        // At home a piece takes a copy: the one in this slot, or one in store.
        string worn = GearOwnership.In(progress.PreviewBuild(hero.Id), slot);
        bool Has(string id, bool blueprint) => progress.Home?.Store is { } store ? id == worn || store.CountOf(id) > 0 : blueprint;
        void Add(string id, string name, bool owned, bool starter, int level, bool proficient, string proficiency)
        {
            var missing = new List<string>();
            if (level > progress.LevelOf(hero.Id)) return;
            if (!proficient) missing.Add(proficiency);
            if (occupied) missing.Add("One free hand");
            choices.Add(new(id, name, FreeplayAccess.Blueprint(owned), starter, missing));
        }

        if (slot == FreeplayEquipmentSlot.Weapon)
        {
            Add(hero.Weapon, RosterFeats.Name(hero.Weapon), true, true, 0,
                character.BuildChoices?.Deity == null || FreeplayEquipment.Proficient(character, hero.Weapon), "Trained weapon proficiency");
            if (character.BuildChoices?.Deity is { } deity)
            {
                string starter = FreeplayFaith.StarterWeapon(new() { Deity = deity.DefinitionId });
                Add(starter, RosterFeats.Name(starter), true, true, 0,
                    FreeplayEquipment.Proficient(character, starter), "Trained weapon proficiency");
            }
        }
        else if (slot == FreeplayEquipmentSlot.Armor)
        {
            Add("", "Robes (unarmored)", true, true, 0, true, "");
            if (progress.Home?.Store != null && FreeplayEquipment.ArmorId(new() { HeroId = hero.Id }) is { Length: > 0 } own) Add(own, RosterFeats.Name(own), true, true, 0, true, "");
            foreach (var armor in FreeplayEquipment.ArmorBlueprints)
                Add(armor.Id, armor.Name, Has(armor.Id, progress.ArmorBlueprints.Contains(armor.Id)), false, armor.Level,
                    FreeplayEquipment.ArmorProficiency(character, armor.Tier) >= ProficiencyLevel.Trained,
                    $"Trained {armor.Tier.ToString().ToLowerInvariant()} armor");
            return choices.DistinctBy(choice => choice.Id).ToArray();
        }
        else
        {
            Add("", "Free hand", true, true, 0, true, "");
            Add("dagger", "Dagger", true, true, 0, FreeplayEquipment.Proficient(character, "dagger"), "Trained weapon proficiency");
            if (hero.Class == "Rogue") Add("shortsword", "Shortsword", true, true, 0, true, "");
            Add("shield", "Shield", true, true, 0, true, "");
            if (character.BuildChoices?.Deity != null) Add(FreeplaySymbols.SelectionId, "Religious symbol", true, true, 0, true, "");
            foreach (string light in FreeplayLights.LoadoutIds)
                Add(light, FreeplayLights.Name(light), true, true, 0, true, "");
            if (progress.Home?.Store != null)
                foreach (var shield in FreeplayEquipment.ShieldItems.OrderBy(item => item.Name))
                    Add(FreeplayEquipment.Id(shield), shield.Name, Has(FreeplayEquipment.Id(shield), false), false, shield.Level, true, "");
        }
        foreach (var blueprint in FreeplayEquipment.Blueprints.OrderBy(b => b.Name))
        {
            if (FreeplayEquipment.IsShieldAttachment(blueprint.Weapon))
            {
                if (slot == FreeplayEquipmentSlot.OffHand)
                    Add(blueprint.Weapon, FreeplayEquipment.ShieldSelectionName(blueprint.Weapon),
                        Has(blueprint.Weapon, progress.Blueprints.Contains(blueprint.Id)), false, blueprint.Level, FreeplayEquipment.Proficient(character, blueprint.Weapon), "Trained weapon proficiency");
                continue;
            }
            if (slot == FreeplayEquipmentSlot.OffHand
                && GameDataLoader.FindEquipment(blueprint.Weapon)?.ToWeaponDefinition().Hands != HandRequirement.OneHand) continue;
            Add(blueprint.Weapon, blueprint.Name, Has(blueprint.Weapon, progress.Blueprints.Contains(blueprint.Id)), false, blueprint.Level,
                FreeplayEquipment.Proficient(character, blueprint.Weapon), "Trained weapon proficiency");
        }
        return choices.DistinctBy(choice => choice.Id).ToArray();
    }
}
