using System;
using System.Linq;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

/// <summary>
/// House rule (the user, 2026-11-28): once a fight is fully over, the living heroes rescue the fallen. A fight is fully
/// over when no foe stands. Each downed hero who is alive (at 0 HP, or dying) loses dying, unconscious, the prone each
/// fall gave it and its persistent damage, and goes to 1 HP. Losing dying gives wounded by Core's own rule (dying.json:
/// "Any time you lose the dying condition, you gain the Wounded 1 condition, or increase your wounded condition value by
/// 1 if you already have that condition"). Every other condition stays: frightened, drained, the wounded it had, and the
/// persistent damage of the heroes who stood. A dead hero stays dead. Between fights the same rescue follows a hero
/// going down. A rescuer is a hero who can act (<see cref="CanAct"/>); a sleeping or paralyzed hero is not one. A
/// rescuer also wakes a hero who is asleep with Hit Points, and the night's rest wakes every sleeper
/// (<see cref="WakeSleepers"/>).
/// <para>
/// With no hero able to act, no one can rescue anyone. The rounds play out first: each dying hero rolls its recovery
/// check at the start of its turns and persistent damage keeps ticking, until no hero is dying or has persistent damage,
/// or a hero can act again (<see cref="EncounterOutcome.DownedRoundsGoOn"/>). When every hero and every foe is down the
/// board plays them (<see cref="Ungilded.Combat.CombatSetup.PlayOutDownedRounds"/>); otherwise Core does
/// (<see cref="ConditionTimeOptions.RecoveryChecks"/>), whatever is left of the span, up to <see cref="DownedRoundsLimit"/>.
/// Then the downed get up as the rescue leaves them, so no hero is left dying or unconscious on the map unless the run is
/// lost.
/// </para>
/// <para>
/// Run-loss rule, kept here in one place: a lost fight loses the run (a foe still stands and no hero can act), and so
/// does every hero being dead or stone for good. Every hero down with no foe standing is not a loss while one survives the rounds.
/// </para>
/// </summary>
public sealed partial class FreeplaySession
{
    /// <summary>The most rounds the party's own rounds run: one hour. A guard that play does not reach: a dying value
    /// changes on every recovery check, so the rounds end long before. If it is reached it logs, and a hero still dying
    /// gets up as the rescue leaves it.</summary>
    private const int DownedRoundsLimit = 60 * ConditionTime.RoundsPerMinute;

    private static readonly ConditionTimeOptions DownedRounds = new() { RecoveryChecks = true };

    /// <summary>Between fights the heroes who can act help one with persistent damage.</summary>
    private static readonly ConditionTimeOptions Helped = new() { AlliesHelp = true, HasHealersToolkit = Ungilded.Rules.HealersToolkit.Carries };

    private static bool Downed(PF2eCharacter hero)
        => !hero.Health.IsDead && (hero.Health.CurrentHP <= 0 || hero.Conditions.HasCondition(Condition.Dying));

    /// <summary>Core's one "can act" test (<see cref="FlankingRules.CanAct"/>): alive, above 0 HP, and not unconscious,
    /// paralyzed, petrified or stunned. unconscious.json: "You can't act." A hero who fails it cannot rescue, and its map
    /// actions are closed.</summary>
    public static bool CanAct(PF2eCharacter hero) => FlankingRules.CanAct(hero);

    private bool AnyHeroCanAct => Heroes.Any(CanAct);

    /// <summary>The run-loss rule for a lost fight.</summary>
    private void LoseFight() => Run.Defeated = true;

    /// <summary>The run-loss rule outside a lost fight. True, and the run is lost, when every hero is dead or stone for good.</summary>
    private bool LoseIfNoHeroLeft()
    {
        if (Heroes.Count == 0 || !Heroes.All(hero => hero.Health.IsDead || PetrifiedRules.IsPermanent(hero))) return false;
        Run.Defeated = true;
        return true;
    }

    /// <summary>
    /// The rescue, after a won fight, after a down between fights and after any span of time. Call inside
    /// <see cref="Exploration"/>. With no hero able to act, the party's rounds play out first; they stop when no hero
    /// needs more, when a hero can act again, or at <see cref="DownedRoundsLimit"/>. Then a hero who can act wakes the
    /// sleepers (<see cref="WakeSleepers"/>). Returns the rounds the party's rounds took.
    /// </summary>
    private int RecoverDownedHeroes()
    {
        if (LoseIfNoHeroLeft()) return 0;
        int used = 0;
        if (Heroes.Any(Downed))
        {
            if (!AnyHeroCanAct)
            {
                used = ConditionTime.PassRounds(Heroes, DownedRoundsLimit, DownedRounds).RoundsPassed;
                if (LoseIfNoHeroLeft()) return used;
                if (used >= DownedRoundsLimit && Heroes.Any(EncounterOutcome.NeedsRounds))
                    PF2e.Log.Warn($"[Freeplay] The party's rounds reached {DownedRoundsLimit} with a hero still dying or bleeding; "
                        + "the rescue gets it up.");
            }
            foreach (var hero in Heroes.Where(Downed).ToList()) Rescue(hero);
        }
        WakeSleepers(byNightsRest: false);
        return used;
    }

    /// <summary>
    /// A hero unconscious with Hit Points (asleep). unconscious.json: "Someone shakes you awake with an Interact action",
    /// and "If you are simply asleep, the GM decides you wake up either because you have had a restful night's sleep or
    /// something disrupted that rest." Ruling: a hero who can act wakes every sleeping hero as an Interact, and the night's
    /// rest wakes them too. Core's wake path (<see cref="WakeRules.Wake"/>) ends every unconscious application, so effects
    /// that end on waking end. Core models no sleep that resists a shake. Returns how many woke.
    /// </summary>
    private int WakeSleepers(bool byNightsRest)
    {
        if (!byNightsRest && !AnyHeroCanAct) return 0;
        int woken = 0;
        foreach (var hero in Heroes.Where(WakeRules.CanBeWoken).ToList())
        {
            WakeRules.Wake(hero);
            woken++;
        }
        return woken;
    }

    private static void Rescue(PF2eCharacter hero)
    {
        var conditions = hero.Conditions;
        // unconscious.json: "When you gain this condition, you fall Prone". That prone is still the unconscious's child.
        var falls = conditions.GetAllConditions().Where(c => c.Definition.Condition == Condition.Unconscious)
            .Select(c => c.InstanceId).ToHashSet();
        foreach (var ended in conditions.GetAllConditions().Where(c => c.Definition.Condition == Condition.PersistentDamage
                     || c.Definition.Condition == Condition.Prone && c.ParentConditionId is { } parent && falls.Contains(parent)).ToList())
            conditions.RemoveConditionInstance(ended.InstanceId);
        if (ConditionDatabase.Instance?.Dying is { } dying) conditions.RemoveCondition(dying);
        WakeRules.Wake(hero);
        if (hero.Health.CurrentHP < 1) hero.Health.SetCurrentHP(1);
    }

    /// <summary>Condition time for the party, a round per 6 seconds. Core stops at the end of a round in which a hero
    /// goes down, or before the first round while one is dying; the rescue follows and the rest of the span passes. A
    /// rescued hero with persistent damage can go down again, and each time raises its wounded, so by RAW it dies at dying
    /// 4. The loop ends when the time is used up, the run is lost, or a pass and its rescue leave a hero down. Then a down
    /// the span left (a poison stage at its very end) is rescued too. While a hero has a disease that hurts by the hour the
    /// span passes ten minutes at a time, so another hero can treat the wounds. Call inside <see cref="Exploration"/>.</summary>
    private void PassConditionTime(TimeSpan elapsed)
    {
        long end = Run.Hours * 60L + Run.PreparationMinutes;
        var hpAtStart = Heroes.ToDictionary(hero => hero, hero => hero.Health.CurrentHP);
        while (elapsed > TimeSpan.Zero)
        {
            bool slice = elapsed >= TreatWoundsActivity.Duration && Heroes.Any(hero => HasHourlyDamage(hero, now: false));
            var part = slice ? TreatWoundsActivity.Duration : elapsed;
            var care = slice ? DiseaseWoundCare(hpAtStart) : [];
            foreach (var hero in Heroes) TemporaryImmunityRules.AdvanceTimers(hero, part);
            PassConditionRounds((int)(part.TotalMinutes * ConditionTime.RoundsPerMinute));
            if (!Run.Defeated) FinishDiseaseWoundCare(care, end - (long)elapsed.TotalMinutes);
            elapsed -= part;
        }
        RecoverDownedHeroes();
    }

    private void PassConditionRounds(int left)
    {
        while (left > 0 && !Run.Defeated)
        {
            var passed = ConditionTime.PassRounds(Heroes, left, Helped);
            NotePersistentDamage(passed.PersistentDamage);
            left -= passed.RoundsPassed;
            if (passed.Down.Count == 0) break;
            // The party's rounds may run past the span's end; the run clock counts whole hours and stays as it is.
            left = Math.Max(0, left - RecoverDownedHeroes());
            if (passed.RoundsPassed == 0 && Heroes.Any(Downed)) break;
        }
        RecoverDownedHeroes();
    }
}
