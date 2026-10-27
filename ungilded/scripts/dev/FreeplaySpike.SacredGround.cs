using System;
using System.Linq;
using System.Text.Json;
using PF2e.Core;
using PF2e.Utilities;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckSacredGround()
    {
        var build = new FreeplayBuild { HeroId = "tharr", Picks = [new(4, FreeplayOptions.Class, "sacred-ground")] };
        using var session = new FreeplaySession(new FreeplayProgress { Run = new FreeplayRun { Level = 4,
            Party = [build, new() { HeroId = "player" }, new() { HeroId = "fenwick" }] } }, Rules);
        for (int index = 0; index < session.Heroes.Count; index++)
        {
            var hero = session.Heroes[index]; hero.Health.SetCurrentHP(1);
            hero.GridPosition = new(index * 100, index * 100); hero.AltitudeFeet = index * 50;
        }
        var healer = session.Heroes.Single(hero => hero.Id == "tharr"); int font = healer.Spellcasting.DivineFont.CurrentSlots;
        Check("Sacred Ground is an unlockable level-four Cleric feat", FreeplayOptions.Find("sacred-ground").Level == 4
            && !FreeplayOptions.StarterUnlocks.Contains("sacred-ground"));
        Check("Map consecration heals the party after one minute of prayer and ten minutes remaining", session.UseSacredGround("tharr")
            && session.Run.PreparationMinutes == 11 && session.Heroes.All(hero => hero.Health.CurrentHP == 5));
        Check("Sacred Ground gathers the map party from stale combat coordinates and altitude", session.Heroes.All(hero => hero.GridPosition == healer.GridPosition && hero.AltitudeFeet == 0));
        Check("Sacred Ground spends no font slots and its ten-minute frequency has elapsed", healer.Spellcasting.DivineFont.CurrentSlots == font
            && !TemporaryImmunityRules.Capture(healer).ContainsKey(SacredGroundActivity.FrequencyKey));
        using var restored = new FreeplaySession(JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(session.Progress))!, Rules);
        Check("Sacred Ground healing and expedition time survive reload", restored.Run.PreparationMinutes == 11 && restored.Heroes.All(hero => hero.Health.CurrentHP == 5));
        var voidPatient = restored.Heroes.Single(hero => hero.Id == "player"); voidPatient.Health.HasVoidHealing = true; voidPatient.Health.SetCurrentHP(1);
        Check("A vitality consecration never damages a party member with void healing", restored.UseSacredGround("tharr", SacredGroundKind.Vitality)
            && voidPatient.Health.CurrentHP == 1 && restored.Run.PreparationMinutes == 22);
        Check("An unavailable font type is refused without spending time", !restored.UseSacredGround("tharr", SacredGroundKind.Void) && restored.Run.PreparationMinutes == 22);
        restored.Run.Current = new(99, FreeplayNodeKind.Battle, 1, "forest", "");
        Check("Unresolved fights prevent Sacred Ground without spending time", !restored.UseSacredGround("tharr") && restored.Run.PreparationMinutes == 22);
        restored.Run.Current = null;
        var restoredHealer = restored.Heroes.Single(hero => hero.Id == "tharr");
        using (var prayer = SacredGroundActivity.Begin(restored.Exploration, restoredHealer, SacredGroundKind.Vitality)) prayer.Interrupt();
        restored.Capture();
        using var interrupted = new FreeplaySession(JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(restored.Progress))!, Rules);
        var interruptedHealer = interrupted.Heroes.Single(hero => hero.Id == "tharr");
        Check("Interrupted prayer preserves its frequency restriction through JSON", !interrupted.CanUseSacredGround("tharr")
            && TemporaryImmunityRules.Capture(interruptedHealer)[SacredGroundActivity.FrequencyKey] == 600);
        TemporaryImmunityRules.AdvanceTimers(interruptedHealer, TimeSpan.FromMinutes(10));
        Check("Sacred Ground becomes available when its saved frequency timer expires", interrupted.CanUseSacredGround("tharr"));
        interrupted.ReleasePartyForCombat(); using var combat = new EncounterRuntime(); combat.World.Registry = new CombatantRegistry();
        foreach (var hero in interrupted.Heroes) combat.World.Registry.Register(hero);
        interruptedHealer.GridPosition = new(44, 66); interruptedHealer.AltitudeFeet = 35;
        Check("A live combat runtime prevents map gathering and prayer", !interrupted.UseSacredGround("tharr")
            && interruptedHealer.GridPosition == new PF2e.Vector2Int(44, 66) && interruptedHealer.AltitudeFeet == 35 && interrupted.Run.PreparationMinutes == 22);
    }
}
