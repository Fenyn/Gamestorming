using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Autoload;

namespace Ungilded.Freeplay;

/// <summary>A piece of gear a trip found, or the plan of one.</summary>
public sealed record GearFind(string Id, string Name, bool Armor, bool Blueprint);

/// <summary>The gear of beaten monsters, bosses and chests on a trip from home.</summary>
public sealed partial class FreeplaySession
{
    private const int FightSalt = 9311, ChestSalt = 9337;

    /// <summary>What the monsters of the room leave. The same room and fight always give the same.</summary>
    /// <param name="sure">There is always something, and it need not be theirs.</param>
    private GearFind? FoeGear(bool sure)
    {
        var here = Run.Dungeon!.Here;
        var worn = here.Foes.Select(name => DungeonFights.Find(DataManager.Instance, name)).OfType<PF2e.Data.EnemyDefinition>()
            .SelectMany(foe => (foe.ImportedWeapons ?? new()).Append(foe.ImportedArmor).Append(foe.ImportedShield))
            .Where(item => item != null).SelectMany(item => new[] { item.Slug, item.BaseItem }).Where(id => !string.IsNullOrEmpty(id)).ToHashSet();
        return DealGear(new Random(FreeplayRun.Mix(Run.Dungeon.CurrentRoom.Seed, here.Wins, FightSalt)), worn, sure);
    }

    private GearFind? DealGear(Random rng, IReadOnlySet<string> fits, bool sure)
    {
        var rules = Trip!.Gear;
        var all = GearCatalog.All.Where(piece => piece.Level <= Place!.Level && !rules.Never.Contains(piece.Id)).ToArray();
        var fitting = all.Where(piece => fits.Contains(piece.Id)).ToArray();
        if (fitting.Length == 0) fitting = sure ? all : [];
        if (fitting.Length == 0 || !sure && rng.NextDouble() >= rules.Chance) return null;
        if (rng.NextDouble() < rules.BlueprintChance)
        {
            var unknown = all.Where(piece => !Progress.KnowsBlueprint(piece.Id) && !Run.Haul!.Weapons.Contains(piece.Id) && !Run.Haul.Armors.Contains(piece.Id)).ToArray();
            if (unknown.Length > 0) return Find(unknown, true);
        }
        return Find(fitting, false);

        GearFind Find(IReadOnlyList<GearPiece> from, bool blueprint) => from[rng.Next(from.Count)] is var piece ? new(piece.Id, piece.Name, piece.Armor, blueprint) : null!;
    }

    /// <summary>Put it with the haul and return what the player reads.</summary>
    private string BringGear(GearFind find)
    {
        if (!find.Blueprint) Bring(new GearLoot(find.Id).Key, 1);
        else (find.Armor ? Run.Haul!.Armors : Run.Haul!.Weapons).Add(find.Id);
        return find.Blueprint ? $"Blueprint: {find.Name}" : find.Name;
    }

    private void OpenChestGear()
    {
        var rng = new Random(FreeplayRun.Mix(Run.Dungeon!.CurrentRoom.Seed, Run.Dungeon.Here.Wins, ChestSalt));
        if (DealGear(rng, new HashSet<string>(), sure: true) is { } find) Notice += $" · {BringGear(find)}";
    }
}
