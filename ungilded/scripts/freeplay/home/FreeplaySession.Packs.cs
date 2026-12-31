using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Utilities;
using Ungilded.Rules;

namespace Ungilded.Freeplay;

/// <summary>What each hero carries on a trip from home, by the printed Bulk rules. In Freeplay nothing here does anything.</summary>
public sealed partial class FreeplaySession
{
    private TripHaul? Haul => Trip == null ? null : Progress.Run?.Haul;

    /// <summary>Finds that no hero has taken yet, by item id.</summary>
    public IReadOnlyDictionary<string, int> Finds => Haul?.Items ?? new();

    public IReadOnlyDictionary<string, int> PackOf(string heroId) => Haul?.Packs.GetValueOrDefault(heroId) ?? new();

    private Dictionary<string, int> Pack(string heroId) => Haul!.Packs.TryGetValue(heroId, out var pack) ? pack : Haul.Packs[heroId] = new();

    public string NameOf(string item) => Trip!.ItemName(item);

    /// <summary>The Bulk of one item in tenths.</summary>
    public int BulkOf(string item) => Trip!.BulkOf(item);

    /// <summary>A hero's load.</summary>
    /// <param name="more">Tenths of a Bulk to add to the pack.</param>
    public CarriedLoad LoadOf(PF2eCharacter hero, int more = 0) => CarriedLoadRules.Of(hero, LoadOptions(hero, more));

    private CarriedLoadOptions LoadOptions(PF2eCharacter hero, int more = 0)
    {
        var bonus = PF2e.Spellcasting.Catalog.Spells.Expl2.Expl2Queries.CarryBonus(Heroes, hero);
        int loot = PackOf(hero.Id).Sum(item => Trip!.BulkOf(item.Key) * item.Value);
        // Bombs and elixirs are light items.
        int consumables = hero.Equipment.Consumables is { } held ? held.ItemIds.Sum(held.GetCount) : 0;
        return new()
        {
            WearsBackpack = true, ExtraTenths = HealersToolkit.Carries(hero) ? HealersToolkit.BulkTenths : 0,
            ExtraStowedTenths = Math.Max(0, loot + consumables + more), EncumberedBonus = bonus.Encumbered, MaximumBonus = bonus.Maximum,
        };
    }

    /// <summary>Make the heroes who carry too much encumbered, and end it on the others. It runs in the runtime that is open.</summary>
    public void WeighParty()
    {
        if (Haul == null) return;
        foreach (var hero in Heroes.Where(hero => !hero.Health.IsDead)) CarriedLoadRules.UpdateEncumbered(hero, LoadOptions(hero));
    }

    /// <summary>The snapshot without the Encumbered of the load, which would come back as one that no change of the load ends.</summary>
    private static FreeplayResources WithoutLoad(PF2eCharacter hero, FreeplayResources state)
    {
        if (ConditionDatabase.Instance?.Encumbered is not { } encumbered || state.Conditions is not { } saved
            || !hero.Conditions.HasConditionFrom(encumbered, CarriedLoadConditionSource.Instance)) return state;
        int own = Array.FindIndex(saved, one => one.ConditionId == Condition.Encumbered && one.DurationType == nameof(DurationType.Permanent));
        if (own >= 0) state.Conditions = saved.Where((_, index) => index != own).ToArray();
        return state;
    }

    private bool CanCarry(PF2eCharacter hero, string item)
        => !hero.Health.IsDead && (GearLoot.Parse(item) is not { Own: true } || PackOf(hero.Id).ContainsKey(item));

    /// <summary>How many of an item, up to <paramref name="count"/>, a hero can take without going over what they can carry at all.</summary>
    public int RoomFor(PF2eCharacter hero, string item, int count)
    {
        if (!CanCarry(hero, item)) return 0;
        int bulk = Trip!.BulkOf(item), fits = 0;
        while (fits < count && LoadOf(hero, bulk * (fits + 1)).State != CarriedLoadState.OverMaximum) fits++;
        return fits;
    }

    private bool HasRoomFor(string? item) => Haul == null || item == null || Heroes.Any(hero => RoomFor(hero, item, 1) > 0);

    /// <summary>Give each find to the hero with the most room before they are encumbered.</summary>
    /// <param name="most">The heaviest load a hero may get by it.</param>
    /// <param name="wholly">Give out nothing unless all of it fits.</param>
    private bool Share(CarriedLoadState most, bool wholly)
    {
        var added = Heroes.ToDictionary(hero => hero.Id, _ => 0);
        var given = new List<(string Hero, string Item)>();
        bool all = true;
        foreach (var (item, count) in Haul!.Items.OrderByDescending(item => Trip!.BulkOf(item.Key)).ToList())
            for (int n = 0; n < count; n++)
            {
                int bulk = Trip!.BulkOf(item);
                var to = Heroes.Where(hero => CanCarry(hero, item)).Select(hero => (Hero: hero, Load: LoadOf(hero, added[hero.Id] + bulk)))
                    .Where(one => one.Load.State <= most).OrderByDescending(one => one.Load.EncumberedLimit * 10 - one.Load.Tenths).FirstOrDefault().Hero;
                if (to == null)
                {
                    if (wholly) return false;
                    all = false;
                    break;
                }
                added[to.Id] += bulk;
                given.Add((to.Id, item));
            }
        foreach (var (hero, item) in given) Move(null, hero, item, 1);
        return all;
    }

    /// <summary>Hand out the new finds when that encumbers nobody. Otherwise they wait for the player.</summary>
    /// <param name="drinker">Who used up a potion, if one is gone.</param>
    internal void ShareFinds(string? drinker = null)
    {
        if (Haul == null || Run.Defeated) return;
        CountPotions(drinker);
        Share(CarriedLoadState.Fine, wholly: true);
    }

    /// <summary>Give out as much as the party can carry at all.</summary>
    public void TakeAll()
    {
        if (!Share(CarriedLoadState.Fine, wholly: false)) Share(CarriedLoadState.Encumbered, wholly: false);
        Capture();
    }

    /// <summary>The potions of the run are one number. Bring what the packs hold of them in line with it.</summary>
    private void CountPotions(string? drinker)
    {
        string potion = Trip!.Potion;
        int packed = Finds.GetValueOrDefault(potion) + Haul!.Packs.Values.Sum(pack => pack.GetValueOrDefault(potion));
        if (Run.Potions > packed) Haul.Items.Change(potion, Run.Potions - packed);
        for (; packed > Math.Max(0, Run.Potions); packed--)
        {
            var from = Finds.ContainsKey(potion) ? Haul.Items : drinker != null && PackOf(drinker).ContainsKey(potion) ? Pack(drinker)
                : Haul.Packs.Values.MaxBy(pack => pack.GetValueOrDefault(potion))!;
            from.Change(potion, -1);
        }
    }

    /// <summary>Hand the potions out at the start and return how many stay behind.</summary>
    private int PackPotions()
    {
        CountPotions(null);
        Share(CarriedLoadState.Fine, wholly: false);
        int left = Finds.GetValueOrDefault(Trip!.Potion);
        Haul!.Items.Remove(Trip.Potion);
        Run.Potions -= left;
        Haul.PotionsBrought -= left;
        return left;
    }

    private void Move(string? from, string? to, string item, int count)
    {
        (from == null ? Haul!.Items : Pack(from)).Change(item, -count);
        if (to != null) Pack(to).Change(item, count);
    }

    /// <summary>Give an item to a hero, as many as they can carry.</summary>
    /// <param name="from">The hero who has it, or null for a find.</param>
    /// <returns>How many changed hands.</returns>
    public int GiveLoot(string? from, string to, string item, int count)
    {
        if (Haul == null || from == to || Heroes.FirstOrDefault(hero => hero.Id == to) is not { } hero) return 0;
        count = Math.Min(count, (from == null ? Finds : PackOf(from)).GetValueOrDefault(item));
        count = RoomFor(hero, item, count);
        if (count <= 0) return 0;
        Move(from, to, item, count);
        Capture();
        return count;
    }

    /// <summary>Whether an item can stay behind.</summary>
    public bool MayLeave(string item) => Trip!.MayLeave(item);

    /// <summary>Leave an item where the party stands.</summary>
    /// <param name="from">The hero who has it, or null for a find.</param>
    public bool LeaveLoot(string? from, string item, int count)
    {
        if (Haul == null || !MayLeave(item)) return false;
        count = Math.Min(count, (from == null ? Finds : PackOf(from)).GetValueOrDefault(item));
        if (count <= 0) return false;
        (from == null ? Haul.Items : Pack(from)).Change(item, -count);
        if (item == Trip!.Potion) Run.Potions -= count;
        Capture();
        return true;
    }

    /// <summary>Leave every find nobody took. What can't stay behind has no Bulk, so the first living hero takes it.</summary>
    public void LeaveFinds()
    {
        foreach (var (item, count) in Finds.ToList())
            if (!LeaveLoot(null, item, count) && Heroes.FirstOrDefault(hero => !hero.Health.IsDead) is { } hero) Move(null, hero.Id, item, count);
        Capture();
    }
}
