using System.Collections.Generic;
using System.Linq;
using PF2e.Data;

namespace Ungilded.Freeplay;

/// <summary>Where gear that nobody wears is kept, by <see cref="GearLoot.Key"/>.</summary>
public interface IGearStore
{
    IReadOnlyDictionary<string, int> Items { get; }
    void Add(string item, int count);
}

/// <summary>At home a hero has the gear their class starts with for nothing. Any other piece is one copy that is worn, carried or stored.</summary>
public static class GearOwnership
{
    /// <summary>Whether a hero of the build has the piece without owning a copy.</summary>
    public static bool IsFree(FreeplayBuild build, FreeplayEquipmentSlot slot, string id)
    {
        if (id.Length == 0) return true;
        var role = FreeplayRoster.Find(build.HeroId);
        return slot switch
        {
            FreeplayEquipmentSlot.Weapon => id == role.Weapon || role.Class == "Cleric" && id == FreeplayFaith.StarterWeapon(build),
            FreeplayEquipmentSlot.Armor => id == FreeplayEquipment.ArmorId(new() { HeroId = build.HeroId }),
            _ => id is "shield" or "dagger" || id == FreeplaySymbols.SelectionId || FreeplayLights.IsLight(id) || role.Class == "Rogue" && id == "shortsword",
        };
    }

    public static string In(FreeplayBuild build, FreeplayEquipmentSlot slot) => slot switch
    {
        FreeplayEquipmentSlot.Weapon => build.Weapon ?? "", FreeplayEquipmentSlot.Armor => build.Armor ?? "", _ => build.OffHand ?? "",
    };

    /// <summary>The copies a build wears.</summary>
    public static IEnumerable<string> Worn(FreeplayBuild build) => new[] { FreeplayEquipmentSlot.Weapon, FreeplayEquipmentSlot.OffHand, FreeplayEquipmentSlot.Armor }
        .Where(slot => !IsFree(build, slot, In(build, slot))).Select(slot => In(build, slot));

    public static int CountOf(this IGearStore store, string id) => store.Items.Where(item => item.Value > 0 && GearLoot.Parse(item.Key)?.Id == id).Sum(item => item.Value);

    /// <summary>What a hero stops wearing goes to the store, and what they put on comes out of it.</summary>
    /// <param name="heroId">Whose kit keeps the runes of worn weapons.</param>
    /// <param name="before">What they wore, from <see cref="Worn"/>.</param>
    /// <returns>False, with nothing changed, when the store has no copy of a piece.</returns>
    public static bool Change(this HomeRoster home, string heroId, IReadOnlyList<string> before, FreeplayBuild after)
    {
        if (home.Store is not { } store) return true;
        var (off, on) = (before.ToList(), Worn(after).ToList());
        foreach (string same in on.ToList()) if (off.Remove(same)) on.Remove(same);
        if (on.GroupBy(id => id).Any(need => store.CountOf(need.Key) < need.Count())) return false;
        var kit = home.Of(heroId).Kit;
        foreach (string id in off)
        {
            bool stillUsed = Worn(after).Contains(id) || IsFree(after, FreeplayEquipmentSlot.Weapon, id);
            var kept = stillUsed ? null : kit.Weapons.Find(weapon => weapon.Id == id);
            if (kept != null) kit.Weapons.Remove(kept);
            store.Add((kept != null ? GearLoot.Of(kept) : new(id)).Key, 1);
        }
        foreach (string id in on)
        {
            var best = store.Items.Where(item => item.Value > 0).Select(item => GearLoot.Parse(item.Key)).OfType<GearLoot>().Where(gear => gear.Id == id)
                .OrderByDescending(gear => gear.Potency).ThenByDescending(gear => gear.Striking).ThenByDescending(gear => gear.RuneIds.Length).First();
            store.Add(best.Key, -1);
            if (!best.Plain) kit.Keep(best);
        }
        return true;
    }

    /// <summary>Remember the runes of a weapon that is worn now.</summary>
    public static void Keep(this HeroKit kit, GearLoot gear)
    {
        kit.Weapons.RemoveAll(weapon => weapon.Id == gear.Id);
        kit.Weapons.Add(new(gear.Id, gear.Potency, gear.StrikingLevel, gear.RuneIds, 0, 0, ""));
    }

    /// <summary>Runes that a save from before gear was counted kept for weapons the hero does not wear. Each becomes a stored weapon.</summary>
    public static void StoreSpareRunes(this FreeplayProgress progress)
    {
        if (progress.Home is not { Store: { } store } home) return;
        foreach (var (hero, standing) in home.Heroes.Where(hero => FreeplayRoster.Has(hero.Key)))
        {
            var build = progress.PreviewBuild(hero);
            var worn = Worn(build).ToHashSet();
            foreach (var spare in standing.Kit.Weapons.Where(weapon => !worn.Contains(weapon.Id) && !IsFree(build, FreeplayEquipmentSlot.Weapon, weapon.Id)
                && !IsFree(build, FreeplayEquipmentSlot.OffHand, weapon.Id) && FreeplayWeaponInventory.Find(weapon.Id) != null).ToList())
            {
                standing.Kit.Weapons.Remove(spare);
                store.Add(GearLoot.Of(spare).Key, 1);
            }
        }
    }
}
