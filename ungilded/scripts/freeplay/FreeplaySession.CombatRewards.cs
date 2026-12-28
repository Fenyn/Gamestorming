using System;
using System.Linq;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    public FreeplayCombatReward? PreviewCombatReward(bool won)
    {
        if (!won || Run.CurrentResolved || Run.Current?.Kind is not (FreeplayNodeKind.Battle or FreeplayNodeKind.Boss)) return null;
        bool boss = Run.Current.Kind == FreeplayNodeKind.Boss;
        if (Trip != null) return TripReward(boss);
        return new(boss ? Rules.RunLevelXp : Rules.RunLevelXp / 2, boss ? 100 : 40, boss ? 4 : 1,
            (boss ? 40 : 15) + Run.Threat * 5, boss ? FindBlueprintReward() : null,
            FreeplayAchievements.PreviewVictory(Progress, boss ? Run.Current.Boss : null));
    }

    private FreeplayBlueprintReward? FindBlueprintReward()
    {
        var remaining = FreeplayEquipment.Blueprints.Where(b => !Progress.Blueprints.Contains(b.Id))
            .Select(b => new FreeplayBlueprintReward(b.Id, b.Name, false))
            .Concat(FreeplayEquipment.ArmorBlueprints.Where(b => !Progress.ArmorBlueprints.Contains(b.Id))
                .Select(b => new FreeplayBlueprintReward(b.Id, b.Name, true)))
            .Where(b => Run.Haul is not { } haul || !(b.Armor ? haul.Armors : haul.Weapons).Contains(b.Id)).ToArray();
        return remaining.Length == 0 ? null : remaining[new Random(FreeplayRun.Mix(Run.Seed, Run.Step, 91)).Next(remaining.Length)];
    }
}
