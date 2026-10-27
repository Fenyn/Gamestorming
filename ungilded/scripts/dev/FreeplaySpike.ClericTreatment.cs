using System;
using System.Linq;
using System.Text.Json;
using PF2e.Utilities;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericTreatment()
    {
        var build = new FreeplayBuild { HeroId = "tharr", Picks = [new(1, FreeplayOptions.Class, "healing-hands"), new(6, FreeplayOptions.Class, "magic-hands")] };
        using var session = new FreeplaySession(new FreeplayProgress { Run = new FreeplayRun { Level = 6,
            Party = [build, new() { HeroId = "player" }, new() { HeroId = "fenwick" }] } }, Rules);
        var patient = session.Heroes.Single(hero => hero.Id == "player"); patient.Health.SetCurrentHP(1);
        session.Exploration.Random.EnqueueD20(5); session.Exploration.Random.EnqueueDie(3, 3);
        Check("Map treatment uses Magic Hands and spends ten minutes", session.TreatWounds("tharr", "player", 15)
            && session.Run.PreparationMinutes == 10 && patient.Health.CurrentHP == 13);
        Check("A different healer cannot bypass Treat Wounds immunity", !session.TreatWounds("fenwick", "player", 15) && session.Run.PreparationMinutes == 10);
        using var restored = new FreeplaySession(JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(session.Progress))!, Rules);
        var loaded = restored.Heroes.Single(hero => hero.Id == "player");
        Check("Loading preserves the patient's remaining fifty minutes of immunity", TemporaryImmunityRules.Capture(loaded).TryGetValue("treat-wounds", out double remaining) && remaining == 3000
            && !restored.TreatWounds("tharr", "player", 15));
        TemporaryImmunityRules.AdvanceTimers(loaded, TimeSpan.FromMinutes(50)); restored.Run.Hours = 1; restored.Run.PreparationMinutes = 0;
        restored.Exploration.Random.EnqueueD20(5); restored.Exploration.Random.EnqueueDie(3, 3);
        Check("Treatment becomes available again and can decline Magic Hands", restored.TreatWounds("tharr", "player", 15, false)
            && loaded.Health.CurrentHP == 19 && restored.Run.PreparationMinutes == 10);
        restored.Run.Current = new(99, FreeplayNodeKind.Battle, 1, "forest", "");
        restored.Heroes.Single(hero => hero.Id == "tharr").Health.SetCurrentHP(1);
        Check("Unresolved fights block treatment without spending time", !restored.TreatWounds("tharr", "tharr", 15) && restored.Run.PreparationMinutes == 10);
        restored.Run.Current = null;
        Check("Untrained treatment DCs are refused without spending time", !restored.TreatWounds("tharr", "tharr", 40) && restored.Run.PreparationMinutes == 10);
    }
}
