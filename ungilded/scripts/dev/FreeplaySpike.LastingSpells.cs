using System;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Nodes;
using PF2e.Conditions;
using PF2e.Data;
using PF2e.Spellcasting.Afflictions;
using PF2e.Spellcasting.Effects;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private const string HourEffectId = "freeplay-spike-hour";
    private const string TestAfflictionId = "freeplay-spike-affliction";

    private void CheckLastingSpellSave()
    {
        var hour = new SpellEffectDefinition { Id = HourEffectId, Name = "Spike Hour", Duration = SpellEffectDuration.Hours, DurationValue = 1 };
        hour.Grants.Add(new ModifierGrant(StatType.AttackRoll, ModifierType.Status, 1));
        SpellEffectCatalog.Register(hour);
        AfflictionCatalog.Register(TestAfflictionId, () => new AfflictionDefinition
        {
            Id = TestAfflictionId, Name = "Spike Affliction", Level = 1, Tag = AfflictionTag.Disease, Traits = new[] { "disease" },
            MaximumSeconds = AfflictionTime.Day,
            Stages = { new AfflictionStage { Description = "Enfeebled 1", Conditions = { new AfflictionCondition(Condition.Enfeebled, 1) }, IntervalSeconds = AfflictionTime.Day } },
        });

        var progress = new FreeplayProgress();
        var session = new FreeplaySession(progress, Rules); session.Start(5150);
        var caster = session.Heroes.First(h => h.Id == "tharr");
        var target = session.Heroes.First(h => h.Id == "player");
        SpellEffects.Apply(hour, target, caster, 1, HourEffectId);
        SpellDurations.AdvanceTime(session.Heroes, TimeSpan.FromMinutes(30));
        var afflicted = session.Heroes.First(h => h.Id == "elara");
        AfflictionRules.Afflict(session.Exploration, caster, afflicted, AfflictionCatalog.Resolve(TestAfflictionId), DegreeOfSuccess.Failure, 15);
        double remaining = AfflictionRules.Find(afflicted, TestAfflictionId)?.Remaining ?? -1;
        session.Capture();

        var json = new JsonSerializerOptions { IncludeFields = true };
        string text = JsonSerializer.Serialize(progress, json);
        var restored = new FreeplaySession(JsonSerializer.Deserialize<FreeplayProgress>(text, json)!, Rules);
        var restoredTarget = restored.Heroes.First(h => h.Id == "player");
        var restoredCaster = restored.Heroes.First(h => h.Id == "tharr");
        var kept = SpellEffects.On(restoredTarget).FirstOrDefault(e => e.Definition.Id == HourEffectId);
        Check("A 1-hour spell effect survives a freeplay save with 30 minutes left", kept is { IsActive: true, RemainingRounds: 300 });
        Check("The restored effect keeps its caster", kept != null && kept.CasterId == restoredCaster.Id
            && (kept.Caster == null || ReferenceEquals(kept.Caster, restoredCaster)));
        Check("Loading the save leaves HP unchanged", restoredTarget.Health.CurrentHP == target.Health.CurrentHP);

        SpellDurations.AdvanceTime(restored.Heroes, TimeSpan.FromMinutes(29));
        Check("The restored effect is active 1 minute before it ends", SpellEffects.Has(restoredTarget, HourEffectId));
        SpellDurations.AdvanceTime(restored.Heroes, TimeSpan.FromMinutes(1));
        Check("The restored effect ends when its hour is up", !SpellEffects.Has(restoredTarget, HourEffectId) && kept is { IsActive: false });

        var restoredAfflicted = restored.Heroes.First(h => h.Id == "elara");
        var affliction = AfflictionRules.Find(restoredAfflicted, TestAfflictionId);
        Check("A spell affliction survives a freeplay save at its stage and timer", affliction is { Stage: 1, DC: 15 }
            && Math.Abs(affliction.Remaining - remaining) < 0.001 && remaining > 0);
        Check("The restored affliction applies its stage conditions",
            restoredAfflicted.Conditions.GetConditionValue(ConditionDatabase.Instance!.GetCondition(Condition.Enfeebled)!) == 1);

        var old = JsonNode.Parse(text)!;
        foreach (var entry in old["Run"]!["Resources"]!.AsObject()) entry.Value!.AsObject().Remove("Lasting");
        var legacy = new FreeplaySession(JsonSerializer.Deserialize<FreeplayProgress>(old.ToJsonString(), json)!, Rules);
        Check("A save without lasting spell state loads with no effects", legacy.Heroes.Count == 4
            && legacy.Run.Resources.Values.All(r => r.Lasting == null)
            && !SpellEffects.Has(legacy.Heroes.First(h => h.Id == "player"), HourEffectId));
    }
}
