using System;
using System.Threading.Tasks;
using Godot;
using Ungilded.Content;
using Ungilded.Story;
using EncounterOutcome = Ungilded.Story.EncounterOutcome;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// Roamer fights on the same combat scene and with the same heroes as the four encounters. The
/// board comes from <see cref="FieldBattles"/>, the pack from the <see cref="FieldEncounter"/>, and
/// <see cref="FreeFightScript"/> plays no steps: initiative is rolled and the player fights. The
/// stage index is <see cref="FieldIndex"/>, so <see cref="CurrentEncounter"/> reads 0 during one.
/// Less time passes between roamer fights than between encounters.
/// </summary>
public partial class PrologueEncounterRunner
{
    /// <summary>The stage index of a roamer fight.</summary>
    public const int FieldIndex = 0;

    /// <summary>Minutes that pass before a roamer fight (the walk to it).</summary>
    [Export] public int MinutesBetweenRoamerFights { get; set; } = 10;

    /// <summary>The prepared roamer fight, or null.</summary>
    public FieldEncounter? CurrentFieldFight { get; private set; }

    public async Task PrepareField(FieldEncounter encounter)
    {
        var scene = EnsureScene();
        string key = $"field {encounter.Id}";
        int attempt = NextAttempt(key);
        PrepareHeroes(key, attempt, MinutesBetweenRoamerFights);
        var battle = FieldBattles.Build(encounter);
        CurrentFieldFight = encounter;
        await StartStage(FieldIndex, attempt, scene, battle, new FreeFightScript(ClaimTip));
    }

    public Task<EncounterOutcome> RunField(FieldEncounter encounter)
    {
        if (CurrentFieldFight?.Id != encounter.Id)
            throw new InvalidOperationException($"[PrologueRunner] roamer fight {encounter.Id} was not prepared.");
        return Run(FieldIndex);
    }

    public void ReleaseField(FieldEncounter encounter)
    {
        Release(FieldIndex);
        CurrentFieldFight = null;
    }

    /// <summary>A chest's items go into the holder's consumables as ordinary found items, so they
    /// outlive the daily preparations and come into every later fight.</summary>
    public void Grant(ChestLoot loot)
    {
        EnsureHeroes();
        var holder = loot.Holder == LootHolder.Friend ? Friend : Player;
        holder.Equipment.Consumables.Add(loot.ItemId, loot.Count, PF2e.CharacterComponents.ConsumableLifetime.Permanent);
        GD.Print($"[PrologueRunner] {holder.Name} takes {loot.Count} {loot.ItemId} from {loot.Chest}.");
    }
}
