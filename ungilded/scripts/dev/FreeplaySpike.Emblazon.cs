using System;
using System.Linq;
using System.Text.Json;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckEmblazonArmament()
    {
        var build = new FreeplayBuild { HeroId = "tharr", Emblazon = "weapon",
            Picks = [new(2, FreeplayOptions.Class, "emblazon-armament")] };
        var savedBuild = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(build.Copy()))!;
        var hero = PresetCharacters.BuildFreeplay(savedBuild, 3);
        Check("Emblazon is an unlockable level-two Cleric feat", FreeplayOptions.Find("emblazon-armament").Level == 2
            && !FreeplayOptions.StarterUnlocks.Contains("emblazon-armament"));
        Check("Starting armament assignment survives copying and JSON", savedBuild.Emblazon == "weapon"
            && EmblazonArmamentRules.FollowsSymbol(hero, hero.Equipment.MainHandWeapon));
        var session = new FreeplaySession(new FreeplayProgress { Run = new FreeplayRun { Level = 3, Party = [savedBuild] } }, Rules);
        Check("A marked starting weapon survives run construction", session.Heroes[0].Equipment.MainHandWeapon.Emblazon != null);
        var shield = session.Heroes[0].Equipment.EquippedShield;
        Check("Cleric has a shield for preparation", shield != null);
        if (shield == null) return;
        int hardness = shield.Hardness;
        Check("Map preparation spends ten minutes", session.EmblazonArmament("tharr", "shield") && session.Run.PreparationMinutes == 10);
        Check("Preparing a shield replaces the weapon symbol and increases hardness", shield.Hardness == hardness + 1
            && session.Heroes[0].Equipment.MainHandWeapon.Emblazon == null);
        ItemRules.AdvanceTime(session.Heroes, TimeSpan.FromDays(1)); session.Capture();
        double remaining = shield.Emblazon!.RemainingSeconds;
        var restored = new FreeplaySession(JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(session.Progress))!, Rules);
        Check("Symbols retain their item and remaining lifetime after loading", restored.Heroes[0].Equipment.EquippedShield.Emblazon?.RemainingSeconds == remaining
            && restored.Heroes[0].Equipment.MainHandWeapon.Emblazon == null);
        restored.Run.Current = new(99, FreeplayNodeKind.Battle, 1, "forest", ""); restored.Run.CurrentResolved = false;
        Check("An unresolved encounter blocks preparation without advancing time", !restored.EmblazonArmament("tharr", "weapon")
            && restored.Run.PreparationMinutes == 10);
        restored.Run.Current = null;
        ItemRules.AdvanceTime(restored.Heroes, TimeSpan.FromDays(365)); restored.Capture(); restored.Rebuild();
        Check("Rebuilding does not renew expired or replaced symbols", restored.Heroes[0].Equipment.EquippedShield.Emblazon == null
            && restored.Heroes[0].Equipment.MainHandWeapon.Emblazon == null);
    }
}
