using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;

namespace Ungilded.Freeplay;

/// <summary>What a hero carries from one trip to the next that the build does not say: runes on weapons, and the pack.</summary>
public sealed class HeroKit
{
    /// <summary>Weapons with runes. The build says which weapon is in hand.</summary>
    public List<FreeplayCarriedWeapon> Weapons { get; set; } = new();
    public List<FreeplayCarriedItem> Pack { get; set; } = new();
    public int UnarmedPotency { get; set; }
    public StrikingRuneLevel UnarmedStriking { get; set; }
    public string[] UnarmedRunes { get; set; } = [];

    /// <param name="packToo">False leaves the pack as it was before the trip.</param>
    public static HeroKit Take(PF2eCharacter hero, HeroKit before, bool packToo)
    {
        var carried = FreeplayWeaponInventory.Capture(hero);
        var kit = new HeroKit
        {
            Weapons = before.Weapons.ToList(), Pack = before.Pack,
            UnarmedPotency = before.UnarmedPotency, UnarmedStriking = before.UnarmedStriking, UnarmedRunes = before.UnarmedRunes,
        };
        foreach (var weapon in carried.Items.Where(weapon => weapon.Potency > 0 || weapon.Striking > (int)StrikingRuneLevel.None || weapon.Runes.Length > 0))
        {
            kit.Weapons.RemoveAll(kept => kept.Id == weapon.Id);
            kit.Weapons.Add(weapon with { Hand = "", State = null });
        }
        if (hero.Equipment.UnarmedAttack is { } fists && fists.PotencyBonus > 0)
            (kit.UnarmedPotency, kit.UnarmedStriking, kit.UnarmedRunes) = (fists.PotencyBonus, fists.Striking, fists.PropertyRunes.Select(rune => rune.ItemId).ToArray());
        // A poison from daily preparations is gone by the next day.
        if (packToo) kit.Pack = carried.OtherItems.Where(item => item.State?.Dose?.Batch == null).Select(item => item with { Hand = "" }).ToList();
        return kit;
    }

    /// <summary>Put the kit on a hero fresh from the build.</summary>
    public void Give(PF2eCharacter hero)
    {
        var carried = FreeplayWeaponInventory.Capture(hero);
        var extra = Pack.Where(item => carried.OtherItems.All(own => own.Id != item.Id)).ToArray();
        if (extra.Length > 0 || carried.Items.Any(item => Weapons.Any(kept => kept.Id == item.Id)))
        {
            carried.OtherItems = carried.OtherItems.Concat(extra).ToArray();
            carried.Items = carried.Items.Select(item => Weapons.Find(kept => kept.Id == item.Id) is { } kept
                ? item with { Potency = kept.Potency, Striking = kept.Striking, Runes = kept.Runes } : item).ToArray();
            carried.Restore(hero);
        }
        if (UnarmedPotency == 0) return;
        var fists = hero.Equipment.EnsureUnarmedAttack();
        (fists.PotencyBonus, fists.Striking) = (UnarmedPotency, UnarmedStriking);
        fists.PropertyRunes.Clear();
        foreach (string id in UnarmedRunes)
            fists.PropertyRunes.Add(PropertyRuneRegistry.CreateDefinition(id) ?? throw new InvalidOperationException($"Unknown unarmed rune: {id}"));
    }
}
