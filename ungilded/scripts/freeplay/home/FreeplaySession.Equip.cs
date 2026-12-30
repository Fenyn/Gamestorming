using System;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

/// <summary>Putting on what the packs hold while a trip is under way. What it replaces goes into the pack. It changes the snapshot of the hero
/// and builds them again from it.</summary>
public sealed partial class FreeplaySession
{
    private const string Main = "main", Off = "off", FreeShield = "shield", ShieldBoss = "shield-boss", ShieldSpikes = "shield-spikes";

    /// <summary>Why a hero can't put on a piece of their pack: "" when they can, and null when it is nothing to wear.</summary>
    public string? CantEquip(string heroId, string item)
    {
        if (Haul == null || Run.Current != null && !Run.CurrentResolved || !PackOf(heroId).ContainsKey(item) || GearLoot.Parse(item) is not { } gear
            || Heroes.FirstOrDefault(hero => hero.Id == heroId) is not { Health.IsDead: false } hero) return null;
        if (gear.Own) return Hands(gear) == HandRequirement.TwoHands || gear.Item?.IsShield != true || !HoldsTwoHanded(hero) ? "" : FreeHand;
        if (gear.Item is not { } kind) return null;
        if (kind.Level > Run.LevelOf(heroId)) return $"Level {kind.Level}";
        if (kind.IsArmor) return FreeplayEquipment.ArmorProficiency(hero, kind.ToArmorDefinition().Category) >= ProficiencyLevel.Trained ? "" : Untrained;
        if ((kind.IsShield || FreeplayEquipment.IsShieldAttachment(gear.Id)) && HoldsTwoHanded(hero)) return FreeHand;
        return kind.IsShield || FreeplayEquipment.Proficient(hero, gear.Id) ? "" : Untrained;
    }

    private const string FreeHand = "One free hand", Untrained = "Not trained";

    private static HandRequirement Hands(GearLoot gear) => gear.Item is { IsWeapon: true } kind ? kind.ToWeaponDefinition().Hands : HandRequirement.OneHand;
    private static bool HoldsTwoHanded(PF2eCharacter hero) => hero.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands;

    /// <summary>Put on a piece of the hero's pack.</summary>
    public bool Equip(string heroId, string item)
    {
        if (CantEquip(heroId, item) != "") return false;
        Capture();
        var gear = GearLoot.Parse(item)!;
        var build = Run.Party.First(one => one.HeroId == heroId);
        var worn = Run.Resources[heroId].Weapons!;
        Pack(heroId).Change(item, -1);
        if (gear.Item?.IsArmor == true) WearArmor(build, worn, gear);
        else if (gear.Item?.IsShield == true || FreeplayEquipment.IsShieldAttachment(gear.Id)) TakeShield(build, worn, gear);
        else TakeWeapon(build, worn, gear);
        Rebuild();
        Capture();
        return true;
    }

    private void WearArmor(FreeplayBuild build, FreeplayWeaponInventory worn, GearLoot gear)
    {
        string old = FreeplayEquipment.ArmorId(build);
        if (old.Length > 0) Pack(build.HeroId).Change(new GearLoot(old, Own: GearOwnership.IsFree(build, FreeplayEquipmentSlot.Armor, old)).Key, 1);
        build.Armor = gear.Id;
        worn.ArmorState = null;
    }

    private void TakeWeapon(FreeplayBuild build, FreeplayWeaponInventory worn, GearLoot gear)
    {
        var kit = Home.Of(build.HeroId).Kit;
        if (worn.Items.FirstOrDefault(weapon => weapon.Hand == Main) is { } old)
        {
            worn.Items = worn.Items.Where(weapon => weapon != old).ToArray();
            PutAway(build, FreeplayEquipmentSlot.Weapon, GearLoot.Of(old));
        }
        build.Weapon = gear.Id;
        if (!gear.Plain) kit.Keep(gear);
        var definition = gear.Item?.ToWeaponDefinition();
        var fresh = definition == null ? null : new WeaponInstance(definition);
        bool two = definition?.Hands == HandRequirement.TwoHands;
        // The off hand is stowed for a weapon of two hands and drawn again after one.
        worn.Items = worn.Items.Select(weapon => two && weapon.Hand == Off ? weapon with { Hand = "" }
            : !two && weapon.Hand == "" && weapon.Id == build.OffHand && worn.Items.All(other => other.Hand != Off) ? weapon with { Hand = Off } : weapon)
            .Append(new(gear.Id, gear.Potency, gear.StrikingLevel, gear.RuneIds, fresh?.ShotsRemaining ?? 0, fresh?.ReloadProgress ?? 0, Main,
                BuiltForSize: FreeplayRoster.Find(build.HeroId).Class == "Barbarian" && build.Instinct == "giant" ? CreatureSize.Large : null)).ToArray();
        if (two) worn.Lights = worn.Lights.Select(light => light.Hand == Off ? light with { Hand = "" } : light).ToArray();
        else if (worn.Lights.All(light => light.Hand != Off) && Array.FindIndex(worn.Lights, light => light.Id == FreeplayEquipment.OffHandId(build)) is >= 0 and var at)
            worn.Lights[at] = worn.Lights[at] with { Hand = Off };
        (worn.ShieldHeld, worn.ShieldBraced) = (!two && worn.ShieldId != null && FreeplayEquipment.IsShieldSelection(FreeplayEquipment.OffHandId(build)), false);
    }

    private void TakeShield(FreeplayBuild build, FreeplayWeaponInventory worn, GearLoot gear)
    {
        ClearOffHand(build, worn);
        bool attached = FreeplayEquipment.IsShieldAttachment(gear.Id);
        build.OffHand = gear.Own ? FreeShield : gear.Id;
        (worn.ShieldId, worn.ShieldAttachmentId) = (attached ? FreeShieldOf(build) : gear.Id, attached ? gear.Id : null);
        (worn.ShieldState, worn.AttachmentState, worn.ShieldRunes, worn.ShieldHeld, worn.ShieldBraced) = (null, null, gear.RuneIds, true, false);
        var state = Run.Resources[build.HeroId];
        (state.ShieldHp, state.ShieldMaxHp) = (FreeplayWeaponInventory.Find(worn.ShieldId)!.MaxHP, null);
        (state.ShieldWeaponPotency, state.ShieldWeaponStriking) = (gear.Potency, gear.StrikingLevel);
    }

    private static string FreeShieldOf(FreeplayBuild build) => FreeplayRoster.Find(build.HeroId).Shield ?? "wooden-shield";

    /// <summary>Put what the off hand holds into the pack. A light stays on the hero.</summary>
    private void ClearOffHand(FreeplayBuild build, FreeplayWeaponInventory worn)
    {
        string old = FreeplayEquipment.OffHandId(build);
        worn.Lights = worn.Lights.Select(light => light.Hand == Off ? light with { Hand = "" } : light).ToArray();
        if (worn.ShieldId is { } shield)
        {
            var state = Run.Resources[build.HeroId];
            bool own = old == FreeShield || FreeplayEquipment.IsShieldAttachment(old) || old != shield;
            Pack(build.HeroId).Change(new GearLoot(shield, Own: own).Key, 1);
            if (worn.ShieldAttachmentId is { } fitted)
                Pack(build.HeroId).Change(new GearLoot(fitted, state.ShieldWeaponPotency ?? 0, Math.Max(0, (state.ShieldWeaponStriking ?? 0) - (int)StrikingRuneLevel.None),
                    string.Join(',', worn.ShieldRunes)).Key, 1);
            (worn.ShieldId, worn.ShieldAttachmentId, worn.ShieldState, worn.AttachmentState, worn.ShieldRunes, worn.ShieldHeld, worn.ShieldBraced) = (null, null, null, null, [], false, false);
        }
        foreach (var weapon in worn.Items.Where(weapon => weapon.Hand == Off || weapon.Hand == "" && weapon.Id == old).Take(1).ToList())
        {
            worn.Items = worn.Items.Where(one => one != weapon).ToArray();
            PutAway(build, FreeplayEquipmentSlot.OffHand, GearLoot.Of(weapon));
        }
    }

    /// <summary>A weapon a hero has out goes into their pack with its runes. The runes of a free weapon also wait for them at home.</summary>
    private void PutAway(FreeplayBuild build, FreeplayEquipmentSlot slot, GearLoot gear)
    {
        var kit = Home.Of(build.HeroId).Kit;
        bool own = GearOwnership.IsFree(build, slot, slot == FreeplayEquipmentSlot.Weapon && string.IsNullOrEmpty(build.Weapon) ? "" : gear.Id);
        if (!own) kit.Weapons.RemoveAll(weapon => weapon.Id == gear.Id);
        else if (!gear.Plain) kit.Keep(gear);
        Pack(build.HeroId).Change((gear with { Own = own }).Key, 1);
    }

    /// <summary>On a trip from home the found piece in the off hand goes into the pack before a merchant's goods take its place.</summary>
    private void FreeOffHand(string heroId)
    {
        if (Haul == null) return;
        var build = Run.Party.First(one => one.HeroId == heroId);
        if (GearOwnership.IsFree(build, FreeplayEquipmentSlot.OffHand, FreeplayEquipment.OffHandId(build))) return;
        Capture();
        ClearOffHand(build, Run.Resources[heroId].Weapons!);
        build.OffHand = "";
        Rebuild();
    }

    /// <summary>What home pays for a piece of gear at most, or null in Freeplay.</summary>
    public Func<string, int>? HomePrice { get; set; }

    /// <summary>What a merchant asks for a weapon. On a trip from home it is no less than home pays for it.</summary>
    public int WeaponPrice(string id) => HomePrice?.Invoke(id) ?? Rules.WeaponCost;

    /// <summary>Buy a weapon on a trip from home: it is the hero's own copy, and the old one goes into the pack.</summary>
    private bool BuyCopy(string heroId, string id)
    {
        string item = new GearLoot(id).Key;
        var hero = Heroes.First(one => one.Id == heroId);
        if (RoomFor(hero, item, 1) == 0) return false;
        Pack(heroId).Change(item, 1);
        if (CantEquip(heroId, item) != "")
        {
            Pack(heroId).Change(item, -1);
            return false;
        }
        Run.Gold -= WeaponPrice(id);
        return Equip(heroId, item);
    }
}
