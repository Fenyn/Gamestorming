using System;
using System.Collections.Generic;
using Godot;
using PF2e.Actions.SkillActions;
using PF2e.CharacterComponents;
using PF2e.Classes;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Utilities;
using Ungilded.Content;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// The heroes between fights (house rules 2026-10-23). The day starts once, at the first fight:
/// the heroes are built, the Friend makes her daily preparations, and the Treat Wounds and Battle
/// Medicine immunities clear. Each new encounter passes <see cref="MinutesBetweenEncounters"/> on
/// the clock, in which the Friend regains versatile vials. Conditions clear between fights except
/// Wounded, which only a Treat Wounds success or full HP removes; persistent damage ends. Shields
/// are repaired and lowered and reactions come back. A retry of an encounter restores the Friend's
/// consumables to what she carried at its first start.
/// </summary>
public partial class PrologueEncounterRunner
{
    /// <summary>Minutes that pass between two encounters (walking, Treat Wounds, rest).</summary>
    [Export] public int MinutesBetweenEncounters { get; set; } = 60;

    public PrologueClock Clock { get; } = new();

    private readonly Dictionary<int, List<(string Id, ConsumableLifetime Lifetime, int Count)>> _kitAtStart = new();

    /// <summary>Build the heroes and run the daily preparations, once per Prologue.</summary>
    [System.Diagnostics.CodeAnalysis.MemberNotNull(nameof(Player), nameof(Friend))]
    private void EnsureHeroes()
    {
        if (Player != null && Friend != null) return;
        Player = PrologueCast.BuildPlayer();
        Friend = PrologueCast.BuildFriend();
        Clock.Reset();
        _kitAtStart.Clear();
        TreatWoundsResolver.ResetImmunities();
        BattleMedicineAction.ResetImmunities();
    }

    private void PrepareHeroes(int index, int attempt)
    {
        EnsureHeroes();
        var friend = Friend!;
        if (attempt == 1)
        {
            if (index > 1) PassTime(MinutesBetweenEncounters);
            _kitAtStart[index] = Kit(friend.Equipment.Consumables);
        }
        else if (_kitAtStart.TryGetValue(index, out var kit)) RestoreKit(friend.Equipment.Consumables, kit);

        bool fallen = Player!.Health.CurrentHP <= 0 && friend.Health.CurrentHP <= 0;
        foreach (var hero in new ICharacter[] { Player, friend })
        {
            hero.Health.ClearPermanentDeath();
            int wounded = hero.Conditions?.GetConditionValue(Condition.Wounded) ?? 0;
            hero.Conditions?.RemoveAllConditions();
            if (fallen || hero.Health.CurrentHP <= 0) hero.Health.RestoreToFull();
            if (wounded > 0 && hero.Health.CurrentHP < hero.Health.MaxHP && ConditionDatabase.Instance?.Wounded is { } def)
                hero.Conditions?.AddCondition(def, wounded);
            ResetShield(hero);
            hero.Actions?.RestoreReaction();
        }
        GD.Print($"[PrologueRunner] encounter {index} attempt {attempt}: {FriendKitText()}");
    }

    private void PassTime(int minutes)
    {
        Clock.Advance(minutes);
        int regained = AlchemistDailyPreparation.RegainVersatileVials(Friend!, minutes);
        if (regained > 0) GD.Print($"[PrologueRunner] {Friend!.Name} regains {regained} versatile vials.");
    }

    /// <summary>Shield repaired to full HP and lowered.</summary>
    private static void ResetShield(ICharacter hero)
    {
        var shield = hero.Equipment?.Shield;
        if (shield == null || !shield.HasShieldEquipped) return;
        if (shield.IsShieldRaised) shield.LowerShield(hero);
        shield.SetCurrentShieldHP(shield.MaxShieldHP);
    }

    private static List<(string, ConsumableLifetime, int)> Kit(ConsumableInventory inventory)
    {
        var kit = new List<(string, ConsumableLifetime, int)>();
        foreach (string id in inventory.ItemIds)
            foreach (var lifetime in Enum.GetValues<ConsumableLifetime>())
                if (inventory.GetCount(id, lifetime) is > 0 and var count) kit.Add((id, lifetime, count));
        return kit;
    }

    private static void RestoreKit(ConsumableInventory inventory, List<(string Id, ConsumableLifetime Lifetime, int Count)> kit)
    {
        inventory.Clear();
        foreach (var (id, lifetime, count) in kit) inventory.Add(id, count, lifetime);
    }

    /// <summary>Lesser acid flasks, versatile vials and Quick Vials the Friend carries now, for
    /// logs and spikes.</summary>
    public string FriendKitText()
    {
        var inventory = Friend?.Equipment?.Consumables;
        if (inventory == null) return "";
        return $"acid flasks {inventory.GetCount(PF2e.Equipment.AlchemicalItems.AcidFlaskLesserId)}, "
            + $"versatile vials {inventory.GetCount(PF2e.Equipment.AlchemicalItems.VersatileVialId)}";
    }
}
