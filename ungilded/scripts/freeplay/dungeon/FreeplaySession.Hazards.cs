using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Hazards;
using PF2e.Utilities;
using Ungilded.Hazards;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    /// <summary>Deal the hazards of the room the party is in, once.</summary>
    public void DealHazards(DungeonKit kit)
    {
        var dungeon = Run.Dungeon!;
        dungeon.Here.Hazards ??= Place != null ? new() : DungeonHazards.Deal(dungeon, dungeon.Floor, dungeon.Room, FindLevel, new DungeonRooms(dungeon, kit));
    }

    /// <summary>The one look for a hazard, by the hero who searches best.</summary>
    public bool SpotHazard(DungeonHazardState hazard)
    {
        hazard.Looked = true;
        var definition = hazard.Site().Hazard.Numbers.Definition;
        using var runtime = new EncounterRuntime();
        using var binding = runtime.Enter();
        var searcher = Heroes.Where(hero => CanAct(hero) && TrapFinderRules.CanAttemptDiscovery(hero, definition, searching: true)).MaxBy(hero => StatsCalculator.CalculatePerception(hero));
        if (searcher != null) hazard.Seen = TrapFinderRules.Discover(searcher, definition, searching: true) >= DegreeOfSuccess.Success;
        Capture();
        return hazard.Seen;
    }

    /// <summary>True when a hero is trained enough to disable a hazard with a skill.</summary>
    public static bool CanDisable(PF2eCharacter hero, HazardNumbers hazard, Skill skill)
        => hazard.Definition.DisableSkill == skill ? TrapFinderRules.CanDisable(hero, hazard.Definition) : SkillCalculator.GetProficiency(hero, skill) >= hazard.Definition.DisableProficiency;

    /// <summary>One hero tries to disable a hazard. A failure can be tried again; the caller sets the hazard off on a critical failure.</summary>
    public async Task<SkillCheckResult> TryHazard(DungeonHazardState hazard, PF2eCharacter hero, Skill skill)
    {
        using var runtime = new EncounterRuntime();
        using var binding = runtime.Enter();
        var result = await SkillCheckResolver.ResolveVsDCAsync(hero, skill, hazard.Site().Hazard.Numbers.Definition.DisableDC, false);
        if (result.Degree >= DegreeOfSuccess.Success) PassHazard(hazard, wentOff: false);
        Capture();
        return result;
    }

    /// <summary>A hazard goes off on the heroes in it, while the party explores.</summary>
    public async Task<List<HazardHit>> SetOffHazard(DungeonHazardState hazard, IEnumerable<PF2eCharacter> struck)
    {
        var numbers = hazard.Site().Hazard.Numbers;
        List<HazardHit> hits;
        using (var runtime = new EncounterRuntime())
        using (runtime.Enter()) hits = await HazardBlow.ResolveAsync(numbers, struck);
        using (Exploration.Enter())
        {
            // Whoever fell gets up again at once with no fight on.
            if (ConditionDatabase.Instance?.GetCondition(Condition.Prone) is { } prone)
                foreach (var hero in Heroes.Where(hero => !hero.Health.IsDead && hero.Conditions.HasCondition(Condition.Prone))) hero.Conditions.RemoveCondition(prone);
            RecoverDownedHeroes();
        }
        if (numbers.Kind.Loud) Run.Dungeon!.Noise++;
        PassHazard(hazard, wentOff: true);
        Capture();
        return hits;
    }

    /// <summary>What a fight did to the hazards of the room.</summary>
    public void KeepHazards(IEnumerable<HazardSite> sites)
    {
        foreach (var site in sites)
            if (Run.Dungeon?.Here.Hazards?.Find(state => state.At == site.Hazard.At) is { Done: false } state)
            {
                state.Seen |= site.Hazard.Seen;
                state.Rubble = site.Hazard.Rubble.ToList();
                if (site.Hazard.Spent) PassHazard(state, wentOff: true);
            }
    }

    /// <summary>The party goes on past the hazards it has found in the room it is in.</summary>
    private void PassKnownHazards()
    {
        foreach (var hazard in Run.Dungeon?.Here.Hazards ?? new())
            if (hazard is { Seen: true, Done: false }) LearnFrom(hazard);
    }

    private void PassHazard(DungeonHazardState hazard, bool wentOff)
    {
        (hazard.Seen, hazard.Done, hazard.WentOff) = (true, true, wentOff);
        LearnFrom(hazard);
    }

    /// <summary>Experience for a trap, once, whether the party disabled it, went round it or got through it (GM Core, "Experience Points").
    /// A column is no danger until someone pushes it.</summary>
    private void LearnFrom(DungeonHazardState hazard)
    {
        if (hazard.Passed || hazard.Find().Spring == HazardSpring.Push) return;
        hazard.Passed = true;
        int xp = HazardNumbers.Experience(hazard.Level, Run.Level);
        Run.Experience += xp;
        if (Trip != null) EarnXp(xp);
    }
}
