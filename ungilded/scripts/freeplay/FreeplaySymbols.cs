using System;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Import;
using PF2e.Utilities;
using Ungilded.Data;

namespace Ungilded.Freeplay;

public static class FreeplaySymbols
{
    public const string SelectionId = "religious-symbol-wooden";
    public static DeityDefinition[] Deities => FreeplayFaith.Available.Select(id => FreeplayFaith.Deity(id)).ToArray();
    public static string Name(string? deity) => Deities.FirstOrDefault(d => d.DefinitionId == deity)?.DisplayName ?? deity ?? "None";
    public static void Materialize(PF2eCharacter hero, bool wield = false)
    {
        if (hero.BuildChoices?.Deity is not { } patron) return;
        // Wooden religious symbols form one basic starting item; each affiliation is a separate physical item.
        foreach (var deity in DeityFaithRules.FollowedDeities(hero).Prepend(patron).DistinctBy(d => d.DefinitionId))
        {
            if (ItemRules.Owned(hero).Any(item => item.ItemId == SelectionId && ReligiousSymbolRules.DeityId(item) == deity.DefinitionId)) continue;
            var pack = GameDataLoader.FindEquipment(SelectionId);
            var symbol = new ItemInstance(new MiscItemDefinition { ItemId = SelectionId, ItemName = $"{deity.DisplayName} symbol",
                Description = FreeplayFaith.God(deity.DefinitionId)?.Symbol ?? pack?.Description ?? "Religious symbol", Bulk = pack?.Bulk ?? .1f,
                Traits = new(new[] { new TraitDefinition { TraitId = "religious-symbol" } }) });
            ReligiousSymbolRules.Bind(symbol, deity.DefinitionId); hero.Equipment.CarryItem(symbol);
        }
        if (wield) Equip(hero, patron.DefinitionId);
    }
    public static ItemInstance? Find(PF2eCharacter hero, string deity) => ItemRules.Owned(hero)
        .FirstOrDefault(item => item.ItemId == SelectionId && ReligiousSymbolRules.DeityId(item) == deity);
    public static bool CanEquip(PF2eCharacter hero, string deity) => hero.Equipment?.MainHandWeapon?.Hands != HandRequirement.TwoHands
        && Find(hero, deity) is { } symbol && ReligiousSymbolRules.CanUse(hero, symbol);
    public static bool Equip(PF2eCharacter hero, string deity)
    {
        if (!CanEquip(hero, deity)) return false;
        var symbol = Find(hero, deity)!;
        if (hero.Appendages.OffHand?.HeldItem == symbol) return true;
        if (hero.Equipment.IsShieldInHand) hero.Equipment.StowShield(hero);
        if (hero.Appendages.OffHand?.HeldItem is { } held)
        { hero.Appendages.FreeOffHand(); hero.Equipment.CarryItem(held); }
        hero.Equipment.TakeCarriedItem(symbol);
        return hero.Appendages.SetOffHand(symbol);
    }
}
