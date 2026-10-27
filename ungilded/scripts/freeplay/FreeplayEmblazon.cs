using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public static class FreeplayEmblazon
{
    public static bool HasFeat(ICharacter hero) => hero.Features?.ActiveFeatures.OfType<EmblazonArmamentFeature>().Any() == true;
    public static ItemInstance? Item(ICharacter hero, string slot) => slot switch
    {
        "weapon" => hero.Equipment?.MainHandWeapon,
        "off-hand" => hero.Equipment?.OffHandWeapon,
        "shield" => hero.Equipment?.EquippedShield,
        _ => null,
    };
    public static IEnumerable<(string Slot, ItemInstance Item)> Choices(ICharacter hero)
    {
        foreach (string slot in new[] { "weapon", "off-hand", "shield" })
            if (Item(hero, slot) is { } item && EmblazonArmamentRules.CanPrepare(hero, item)) yield return (slot, item);
    }
}
