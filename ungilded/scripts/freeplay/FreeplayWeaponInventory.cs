using System;
using System.Linq;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.Import;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public sealed record FreeplayCarriedWeapon(string Id, int Potency, int Striking, string[] Runes, int Shots, int ReloadProgress, string Hand, string Name = "", ItemStateSnapshot? State = null, PF2e.Data.CreatureSize? BuiltForSize = null);
public sealed record FreeplayCarriedShield(string Id, int Hp, string? Attachment, int Potency, int Striking, string[] Runes, ItemStateSnapshot? State = null, ItemStateSnapshot? AttachmentState = null);
public sealed record FreeplayCarriedItem(string Id, string Name, string Description, float Bulk, string[] Traits,
    bool CloselyGuarded, bool TimeConsumingToRemove, string Hand, ItemStateSnapshot? State = null, bool IsMetal = false);

public sealed record FreeplayCarriedLight(string Id, string Hand, ItemStateSnapshot? State = null);

public sealed class FreeplayWeaponInventory
{
    private static ImportedEquipment? Find(string id) => GameDataLoader.FindEquipment(id) ?? GameDataLoader.Equipment.FirstOrDefault(item => item.Id == id);
    public FreeplayCarriedWeapon[] Items { get; set; } = [];
    public FreeplayCarriedShield[] Shields { get; set; } = [];
    public FreeplayCarriedItem[] OtherItems { get; set; } = [];
    public FreeplayDeck[] Decks { get; set; } = [];
    public FreeplayCarriedLight[] Lights { get; set; } = [];
    public bool ShieldHeld { get; set; }
    public bool ShieldBraced { get; set; }
    public string? ShieldId { get; set; }
    public string? ShieldAttachmentId { get; set; }
    public string[] ShieldRunes { get; set; } = [];
    public ItemStateSnapshot? ShieldState { get; set; }
    public ItemStateSnapshot? AttachmentState { get; set; }
    public ItemStateSnapshot? ArmorState { get; set; }

    public static FreeplayWeaponInventory Capture(PF2eCharacter hero)
    {
        var equipment = hero.Equipment;
        return new()
        {
            Decks = FreeplayPlayingCards.Capture(hero),
            Lights = CarriedLights.HeldLights(hero).Concat(CarriedLights.Stowed(hero)).Distinct()
                .Select(item => new FreeplayCarriedLight(item.ItemId,
                    hero.Appendages.MainHand?.HeldItem == item ? "main" : hero.Appendages.OffHand?.HeldItem == item ? "off" : "", item.CaptureState())).ToArray(),
            ShieldState = equipment.EquippedShield?.CaptureState(), AttachmentState = equipment.EquippedShield?.WeaponAttachment?.CaptureState(),
            ArmorState = equipment.WornArmor?.CaptureState(),
            OtherItems = equipment.CarriedItems.Concat(PF2e.Actions.StowHeldItemAction.Held(hero))
                .Where(item => item is not WeaponInstance && item is not ShieldInstance && item is not PlayingCardDeck && item.Light == null).Distinct()
                .Select(item => new FreeplayCarriedItem(item.ItemId, item.ItemName, item.Definition.Description, item.Bulk,
                    item.Definition.Traits?.Traits.Select(trait => trait.TraitId).ToArray() ?? [], item.CloselyGuarded, item.TimeConsumingToRemove,
                    hero.Appendages.MainHand?.HeldItem == item ? "main" : hero.Appendages.OffHand?.HeldItem == item ? "off" : "", item.CaptureState(), item.Definition.IsMetal)).ToArray(),
            ShieldHeld = equipment.IsShieldInHand, ShieldBraced = ShieldWeaponRules.IsTwoHanded(hero),
            ShieldId = equipment.EquippedShield?.ItemId, ShieldAttachmentId = equipment.EquippedShield?.WeaponAttachment?.ItemId,
            ShieldRunes = equipment.EquippedShield?.WeaponAttachment?.PropertyRunes.Select(rune => rune.ItemId).ToArray() ?? [],
            Shields = equipment.CarriedItems.OfType<ShieldInstance>().Where(shield => shield != equipment.EquippedShield).Select(shield =>
                new FreeplayCarriedShield(shield.ItemId, shield.CurrentHP, shield.WeaponAttachment?.ItemId, shield.WeaponAttachment?.PotencyBonus ?? 0,
                    (int)(shield.WeaponAttachment?.Striking ?? PF2e.Data.StrikingRuneLevel.None), shield.WeaponAttachment?.PropertyRunes.Select(rune => rune.ItemId).ToArray() ?? [],
                    shield.CaptureState(), shield.WeaponAttachment?.CaptureState())).ToArray(),
            Items = equipment.CarriedItems.OfType<WeaponInstance>()
                .Concat(new[] { equipment.MainHandWeapon, equipment.OffHandWeapon }.OfType<WeaponInstance>()).Where(weapon => weapon is not PlayingCardWeapon && weapon.Light == null).Distinct()
                .Select(weapon => new FreeplayCarriedWeapon(weapon.ItemId, weapon.PotencyBonus, (int)weapon.Striking,
                    weapon.PropertyRunes.Select(rune => rune.ItemId).ToArray(), weapon.ShotsRemaining, weapon.ReloadProgress,
                    weapon == equipment.MainHandWeapon ? "main" : weapon == equipment.OffHandWeapon ? "off" : "", weapon.ItemName, weapon.CaptureState(), weapon.BuiltForSize)).ToArray(),
        };
    }
    public void Restore(PF2eCharacter hero) => Restore(hero, null);
    public void Restore(PF2eCharacter hero, System.Collections.Generic.Dictionary<Guid, PlayingCardDeck>? shared)
        => Restore(hero, shared, null);
    public void Restore(PF2eCharacter hero, System.Collections.Generic.Dictionary<Guid, PlayingCardDeck>? shared,
        System.Collections.Generic.Dictionary<Guid, PoisonBatch>? batches)
    {
        batches ??= new();
        // Resolve carried weapon definitions before changing the loadout.
        var equipment = hero.Equipment;
        var builtWeapons = equipment.CarriedItems.OfType<WeaponInstance>()
            .Concat(new[] { equipment.MainHandWeapon, equipment.OffHandWeapon }.OfType<WeaponInstance>()).ToArray();
        var weapons = Items.Select(item =>
        {
            var definition = Find(item.Id)?.ToWeaponDefinition()
                ?? builtWeapons.FirstOrDefault(weapon => weapon.ItemId == item.Id && (item.Name == "" || weapon.ItemName == item.Name))?.WeaponDef
                // A save can name a weapon the game no longer has. A dagger fits either hand.
                ?? Find("dagger")?.ToWeaponDefinition()
                ?? throw new InvalidOperationException($"Unknown carried weapon: {item.Id}");
            var weapon = new WeaponInstance(definition) { PotencyBonus = item.Potency, Striking = (PF2e.Data.StrikingRuneLevel)item.Striking, BuiltForSize = item.BuiltForSize };
            weapon.PropertyRunes.Clear();
            foreach (var rune in item.Runes) weapon.PropertyRunes.Add(PropertyRuneRegistry.CreateDefinition(rune)
                ?? throw new InvalidOperationException($"Unknown carried weapon rune: {rune}"));
            weapon.RestoreLoadState(item.Shots, item.ReloadProgress);
            weapon.RestoreState(item.State, batches);
            return (item.Hand, Weapon: weapon);
        }).ToArray();
        equipment.StowMainHand(); equipment.StowOffHand(); equipment.StowShield(hero); equipment.ClearCarriedItems();
        hero.Appendages.FreeMainHand(); hero.Appendages.FreeOffHand();
        var shield = ShieldId == null ? null : Find(ShieldId)?.ToShieldDefinition()
            ?? throw new InvalidOperationException($"Unknown carried shield: {ShieldId}");
        if (shield != null && equipment.Shield == null) equipment.SetShieldManager(new PF2e.CharacterComponents.ShieldManager(hero, hero.Appendages));
        equipment.Shield?.SetEquippedShield(shield);
        equipment.EquippedShield?.RestoreState(ShieldState, batches); equipment.WornArmor?.RestoreState(ArmorState, batches);
        if (ShieldAttachmentId != null)
        {
            var equippedShield = equipment.EquippedShield
                ?? throw new InvalidOperationException("A saved shield attachment requires a shield.");
            equippedShield.SetWeaponAttachment(new WeaponInstance(Find(ShieldAttachmentId)?.ToWeaponDefinition()
                ?? throw new InvalidOperationException($"Unknown shield attachment: {ShieldAttachmentId}")));
            equipment.EquippedShield.WeaponAttachment.RestoreState(AttachmentState, batches);
            equipment.EquippedShield.WeaponAttachment.PropertyRunes.Clear();
            foreach (var rune in ShieldRunes) equipment.EquippedShield.WeaponAttachment.PropertyRunes.Add(PropertyRuneRegistry.CreateDefinition(rune)
                ?? throw new InvalidOperationException($"Unknown shield rune: {rune}"));
        }
        foreach (var entry in weapons)
        {
            bool restored = entry.Hand switch
            {
                "main" => equipment.DrawMainHand(entry.Weapon), "off" => equipment.DrawOffHand(entry.Weapon), _ => true,
            };
            if (!restored) throw new InvalidOperationException($"Could not restore {entry.Weapon.ItemName} in {entry.Hand} hand.");
            if (entry.Hand == "") equipment.CarryItem(entry.Weapon);
        }
        if (ShieldHeld && !equipment.DrawShield()) throw new InvalidOperationException("Could not restore the held shield.");
        if (ShieldBraced && equipment.Shield?.GripTwoHanded() != true) throw new InvalidOperationException("Could not restore the shield grip.");
        foreach (var item in Shields)
        {
            var carried = new ShieldInstance(Find(item.Id)?.ToShieldDefinition() ?? throw new InvalidOperationException($"Unknown carried shield: {item.Id}"));
            carried.TakeDamage(Math.Max(0, carried.MaxHP - item.Hp));
            carried.RestoreState(item.State, batches);
            if (item.Attachment != null)
            {
                var attachment = new WeaponInstance(Find(item.Attachment)?.ToWeaponDefinition() ?? throw new InvalidOperationException($"Unknown shield attachment: {item.Attachment}"))
                    { PotencyBonus = item.Potency, Striking = (PF2e.Data.StrikingRuneLevel)item.Striking };
                attachment.PropertyRunes.Clear();
                attachment.RestoreState(item.AttachmentState, batches);
                foreach (var rune in item.Runes) attachment.PropertyRunes.Add(PropertyRuneRegistry.CreateDefinition(rune)
                    ?? throw new InvalidOperationException($"Unknown carried shield rune: {rune}"));
                carried.SetWeaponAttachment(attachment);
            }
            equipment.CarryItem(carried);
        }
        foreach (var item in OtherItems)
        {
            ItemInstance carried = item.State?.Dose is { } dose ? new PoisonDose(dose.Poison.Create(), dose.RestoreBatch(batches))
                : new ItemInstance(new MiscItemDefinition { ItemId = item.Id, ItemName = item.Name, Description = item.Description, Bulk = item.Bulk, IsMetal = item.IsMetal,
                Traits = new PF2e.Core.TraitCollection(item.Traits.Select(id => new PF2e.Core.TraitDefinition { TraitId = id }).ToArray()) })
                { CloselyGuarded = item.CloselyGuarded, TimeConsumingToRemove = item.TimeConsumingToRemove };
            carried.RestoreState(item.State, batches);
            bool restored = item.Hand switch
            {
                "main" => hero.Appendages.SetMainHand(carried), "off" => hero.Appendages.SetOffHand(carried), _ => true,
            };
            if (!restored) throw new InvalidOperationException($"Could not restore {item.Name} in {item.Hand} hand.");
            if (item.Hand == "") equipment.CarryItem(carried);
        }
        foreach (var saved in Lights)
        {
            var light = LightItems.Create(saved.Id);
            light.RestoreState(saved.State, batches);
            bool restored = saved.Hand switch
            {
                "main" => light is WeaponInstance mainTorch ? equipment.DrawMainHand(mainTorch) : hero.Appendages.SetMainHand(light),
                "off" => light is WeaponInstance offTorch ? equipment.DrawOffHand(offTorch) : hero.Appendages.SetOffHand(light),
                _ => true,
            };
            if (!restored) throw new InvalidOperationException($"Could not restore {light.ItemName} in {saved.Hand} hand.");
            if (saved.Hand == "") equipment.CarryItem(light);
        }
        FreeplayPlayingCards.Restore(hero, Decks, shared, batches);
    }
}
