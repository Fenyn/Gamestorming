using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting.Catalog.Spells.Expl4;
using PF2e.Spellcasting.Exploration;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    public bool SetAnticipateAmbush(string heroId, bool enabled)
    {
        var hero = Heroes.FirstOrDefault(actor => actor.Id == heroId);
        if (hero == null || Run.Defeated || Run.Drafts.Count > 0 || Run.Current != null && !Run.CurrentResolved
            || enabled && (!RogueFeatCatalog.Has(hero, "anticipate-ambush") || !FlankingRules.CanAct(hero))) return false;
        var activity = enabled ? ExplorationActivity.AnticipateAmbush : ExplorationActivity.None;
        Run.Exploration[heroId] = activity; ExplorationActivityRules.Set(hero, activity); return true;
    }

    /// <summary>Exploration spells are cast only on the map, while the party chooses its next node.</summary>
    public bool CanCastExploration => Progress.Run != null && !Run.Defeated && Run.Drafts.Count == 0 && Run.Current == null;

    /// <summary>The hero's spells that can be cast on the map now. Spells that need a named object are left out,
    /// because freeplay nodes have no objects to name.</summary>
    public IReadOnlyList<ExplorationOption> ExplorationOptions(string heroId)
    {
        var hero = Heroes.FirstOrDefault(h => h.Id == heroId);
        if (hero == null || !CanCastExploration || !CanAct(hero)) return Array.Empty<ExplorationOption>();
        return ExplorationSpells.CastableNow(hero)
            .Where(option => !option.TargetsObjects || ExplorationSpells.Profile(option.SpellId)?.ObjectOptional == true)
            .ToArray();
    }

    public IReadOnlyList<ExplorationRecord> ExplorationRecords => ExplorationSpells.Active(Heroes);

    /// <summary>Casts an exploration spell on the map: pays the slot, stores the record and advances the clock by the cast time.</summary>
    public async Task<ExplorationCastResult> CastExplorationAsync(string heroId, string spellId, string? targetId = null)
    {
        var hero = Heroes.FirstOrDefault(h => h.Id == heroId);
        var option = ExplorationOptions(heroId).FirstOrDefault(o => o.SpellId == spellId);
        if (hero == null || option == null) return new ExplorationCastResult { Reason = "Cannot cast this now." };
        var request = new ExplorationCastRequest();
        if (option.TargetsCreatures)
        {
            var target = Heroes.FirstOrDefault(h => h.Id == targetId) ?? hero;
            request.Creatures.Add(target);
        }
        var resting = BeginIdleRest(hero);
        var result = await ExplorationSpells.CastAsync(Exploration, hero, option.Spell, request);
        if (result.Outcome != PF2e.Actions.ActionExecutionResult.Completed) { _busy = null; Capture(); return result; }
        AdvanceClock(result.TimeSpent);
        AdvanceEquipmentTime(result.TimeSpent);
        EndIdleRest(resting, result.TimeSpent);
        Notice = $"{hero.Name} cast {option.Name}";
        if (result.Detection is { } detection)
            Notice += detection.Any ? $" · Magic within {detection.Request?.RadiusFeet ?? 30} ft" : " · No magic";
        Capture();
        return result;
    }

    private void AdvanceClock(TimeSpan elapsed)
    {
        Run.ExplorationSeconds += (int)Math.Ceiling(elapsed.TotalSeconds);
        Run.PreparationMinutes += Run.ExplorationSeconds / 60; Run.ExplorationSeconds %= 60;
        Run.Hours += Run.PreparationMinutes / 60; Run.PreparationMinutes %= 60;
    }

    /// <summary>Exploration records, spell effects, lasting spells and carried zones lose time with travel, rest and
    /// preparation. Moth's Supper heals first, over the same time.</summary>
    private void AdvanceExplorationTime(TimeSpan elapsed)
    {
        foreach (var hero in Heroes) Expl4Upkeep.HealOverTime(Exploration, hero, elapsed);
        ExplorationSpells.AdvanceTime(Heroes, elapsed);
        PF2e.Spellcasting.Effects.SpellDurations.AdvanceTime(Heroes, elapsed);
    }

    /// <summary>The party leaves the current node: zones and walls left on its board end, then the run moves on.</summary>
    public bool Continue()
    {
        var node = Run.Current;
        if (!Run.Continue()) return false;
        PF2e.Spellcasting.Effects.SpellDurations.LeaveMap(Run.MapKey(node!));
        return true;
    }

    /// <summary>The party reached a node: NextNode records apply here and end. Returns the notice lines for the node.</summary>
    private IReadOnlyList<string> ArriveWithSpells()
        => FreeplayExplorationGrants.Arrival(ExplorationSpells.Arrive(Heroes), Run);

    /// <summary>The party sleeps during rest, so Dream Message reaches its sleeping targets in the party.</summary>
    private void DeliverDreams()
    {
        var ids = Heroes.Select(h => h.Id).ToHashSet();
        foreach (var caster in Heroes)
            foreach (var record in ExplorationSpells.Of(caster).Where(r => r.SpellId == "dream-message").ToArray())
                foreach (var target in record.Targets.Where(t => ids.Contains(t.Id)).ToArray())
                    Expl4Upkeep.DreamReceived(caster, target.Id);
    }
}
