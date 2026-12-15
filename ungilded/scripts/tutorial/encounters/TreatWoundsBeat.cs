using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Rules;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// Treat Wounds after a won fight, through the engine resolver: the healer's trained Medicine check
/// at DC 15. Each attempt takes 10 minutes on the Prologue clock and starts the patient's hour of
/// immunity. A patient at full HP gets no beat. The fight's <see cref="SafetyNet"/> can waive the
/// immunity, make a critical failure harmless and repeat the attempt.
///
/// <see cref="Play"/> is the tutorial's beat (spec sections 3 and 8): one attempt forced to a
/// success, the 2d8 forced to restore all but 1 of the missing HP, and a popup with the id
/// <c>tipId</c> shows the same values before the screen goes black. <see cref="AfterWin"/> is the
/// safety net's: a hero at 0 HP is made stable; the hero who was conscious at the win with the best
/// trained Medicine treats each hero below full HP with live dice, up to
/// <see cref="SafetyNet.TreatWoundsTries"/> attempts each, stopping at full HP; a hero still at 0 HP
/// after them returns to 1 HP (<see cref="ZeroHpWake"/>).
///
/// The hero who is not the healer rests through the beat's minutes (<see cref="IdleRest"/>), which ends its wounded
/// when it was at full HP for all of them.
///
/// Each patient gets one log entry: the action row, every check row, then the HP pair. One dice
/// plate lists every total, and the board plays one Treat Wounds effect and one HP rise. The turn
/// rows then show the patient's conditions as the rules left them (Wounded gone on a success).
/// </summary>
internal static class TreatWoundsBeat
{
    private const string ActionName = "Treat Wounds";
    private const int HealDie = 8;

    /// <summary>Minutes one Treat Wounds takes (Player Core).</summary>
    internal const int Minutes = 10;

    internal static async Task Play(EncounterStage s, string tipId, ICharacter healer, ICharacter patient)
    {
        if (patient.Health == null || patient.Health.CurrentHP >= patient.Health.MaxHP) return;
        int before = patient.Health.CurrentHP;
        var rest = BeginRest(s, healer);
        var rolls = Attempts(s, healer, patient, tries: 1, forced: true);
        if (rolls.Count == 0) return;
        EndRest(s, rest);
        await Present(s, healer, patient, rolls, before);
        await s.ShowValues(tipId, $"[b]{ActionName}[/b]\n{healer.Name} Medicine {string.Join(", ", rolls.Select(r => r.Total))}"
            + $" vs DC {TutorialRolls.FlatDc}: {DegreeText(rolls[^1].Degree)}\n{patient.Name} HP {before} → {patient.Health.CurrentHP}");
    }

    /// <summary>Stabilize the heroes at 0 HP, treat every hero below full HP (the stabilized first),
    /// then wake a hero still at 0 HP at 1 HP.</summary>
    internal static async Task AfterWin(EncounterStage s)
    {
        if (s.Net is not { TreatWoundsAfterWin: true } net) return;
        var heroes = new[] { s.Player, s.Friend };
        var healer = Healer(s, heroes);
        var start = heroes.ToDictionary(h => h, h => h.Health.CurrentHP);
        var rest = BeginRest(s, healer);
        var down = new List<ICharacter>();
        foreach (var hero in heroes)
            if (s.Session.Query(() => ZeroHpWake.Stabilize(hero))) down.Add(hero);
        s.Scene.SyncConditionMarks();
        foreach (var patient in down.Concat(heroes.Except(down)))
        {
            var rolls = healer != null && patient.Health.CurrentHP < patient.Health.MaxHP
                ? Attempts(s, healer, patient, Math.Max(1, net.TreatWoundsTries), forced: false)
                : new List<TreatWoundsResult>();
            if (down.Contains(patient) && ZeroHpWake.IsDown(patient))
            {
                if (rolls.Count == 0) s.Clock.Advance(ZeroHpWake.WakeMinutes);
                s.Session.Run(() => ZeroHpWake.Wake(patient));
            }
            await Present(s, healer ?? patient, patient, rolls, start[patient]);
            s.Scene.SyncConditionMarks();
        }
        EndRest(s, rest);
    }

    /// <summary>The heroes who rest while the healer treats (<see cref="IdleRest"/>), and the clock minute the rest starts.</summary>
    private static (IReadOnlyList<ICharacter> Heroes, long Start) BeginRest(EncounterStage s, ICharacter? healer)
        => (IdleRest.Begin(new[] { s.Player, s.Friend }, healer), s.Clock.Minute);

    /// <summary>End the rest after the minutes the beat passed. A wounded hero it ends loses the mark.</summary>
    private static void EndRest(EncounterStage s, (IReadOnlyList<ICharacter> Heroes, long Start) rest)
    {
        int minutes = (int)(s.Clock.Minute - rest.Start);
        if (s.Session.Query(() => IdleRest.End(rest.Heroes, minutes))) s.Scene.SyncConditionMarks();
    }

    /// <summary>The hero conscious at the win, trained in Medicine, with the best Medicine bonus;
    /// the Friend first of equals. Null when none can treat.</summary>
    internal static ICharacter? Healer(EncounterStage s, IReadOnlyList<ICharacter> heroes)
        => heroes.Where(h => Conscious(h)
                && s.Session.Query(() => SkillCalculator.GetProficiency(h, Skill.Medicine)) >= ProficiencyLevel.Trained)
            .OrderByDescending(h => s.Session.Query(() => SkillCalculator.CalculateSkillBonus(h, Skill.Medicine)))
            .ThenBy(h => ReferenceEquals(h, s.Friend) ? 0 : 1)
            .FirstOrDefault();

    /// <summary>Up to <paramref name="tries"/> attempts while the patient is below full HP, each
    /// applied with its 10 minutes on the clock.</summary>
    private static List<TreatWoundsResult> Attempts(EncounterStage s, ICharacter healer, ICharacter patient, int tries, bool forced)
    {
        // The beat runs after the fight but before its session is released: the forced dice and the
        // rolls belong to that encounter's runtime.
        var session = s.Scene.Session
            ?? throw new InvalidOperationException("Treat Wounds plays before its encounter is released.");
        var rolls = new List<TreatWoundsResult>();
        while (rolls.Count < tries && patient.Health.CurrentHP < patient.Health.MaxHP)
        {
            if (Attempt(s, session, healer, patient, forced) is not { } result) break;
            rolls.Add(result);
        }
        return rolls;
    }

    /// <summary>One check, applied, with its 10 minutes on the clock; null when the patient is still
    /// immune to this healer.</summary>
    private static TreatWoundsResult? Attempt(EncounterStage s, CombatSession session, ICharacter healer, ICharacter patient, bool forced)
    {
        int bonus = session.Query(() => SkillCalculator.CalculateSkillBonus(healer, Skill.Medicine));
        int missing = patient.Health.MaxHP - patient.Health.CurrentHP;
        var options = new TreatWoundsOptions
        {
            CurrentAbsoluteMinute = s.Clock.Minute,
            IgnoreImmunity = s.Net?.WaiveTreatWoundsImmunity == true,
            HarmlessCriticalFailure = s.Net?.HarmlessTreatWoundsCriticalFailure == true,
        };
        var result = session.Query(() =>
        {
            if (forced) s.Force(TutorialHooks.D20ForCheck(bonus, TutorialRolls.FlatDc, EncounterStage.Hit), HealDice(missing));
            var resolved = TreatWoundsResolver.Resolve(healer, patient, TutorialRolls.FlatDc, options);
            if (forced) s.Hooks.ClearForcedDice();
            return resolved;
        });
        if (result.Refused)
        {
            Godot.GD.PushWarning($"[TreatWoundsBeat] {patient.Name} is still immune to {healer.Name}'s Treat Wounds.");
            return null;
        }
        session.Run(() => TreatWoundsResolver.ApplyToCharacter(healer, patient, result));
        s.Clock.Advance(Minutes);
        return result;
    }

    /// <summary>The patient's log entry and plate when attempts were made, else the HP pair alone
    /// when HP changed; then the Treat Wounds effect and one HP rise from <paramref name="before"/>.</summary>
    private static async Task Present(EncounterStage s, ICharacter healer, ICharacter patient, IReadOnlyList<TreatWoundsResult> rolls, int before)
    {
        int after = patient.Health.CurrentHP;
        if (rolls.Count > 0)
        {
            string title = $"{healer.Name} uses {ActionName} on {patient.Name}";
            s.Scene.AppendLog(title);
            foreach (var roll in rolls) s.Scene.AppendCheckLog(CheckLine(roll), plate: false);
            s.Scene.AppendLog($"{patient.Name} HP {before} → {after}", isDetail: true);
            s.Scene.ShowCheckPlate(CheckLine(rolls[^1]), rolls.Select(r => r.Total).ToArray(), title);
            await s.Scene.WaitForRollPlates().WaitAsync(s.Token);
        }
        else if (after != before) s.Scene.AppendLog($"{patient.Name} HP {before} → {after}");
        await s.Scene.PresentHeal(healer, patient, after - before);
    }

    /// <summary>The check row the log and the dice panel parse ("Medicine: 14 + 4 = 18 vs DC 15 → Success").
    /// The degree is the parser's token; the log and the plate show their own outcome words.</summary>
    private static string CheckLine(TreatWoundsResult result)
        => $"Medicine: {result.D20Roll} + {result.MedicineBonus} = {result.Total} vs DC {result.DC} → {result.Degree}";

    /// <summary>A degree as the action cards name it.</summary>
    private static string DegreeText(DegreeOfSuccess degree) => degree switch
    {
        DegreeOfSuccess.CriticalSuccess => "Critical success",
        DegreeOfSuccess.Success => "Success",
        DegreeOfSuccess.CriticalFailure => "Critical failure",
        _ => "Failure",
    };

    private static bool Conscious(ICharacter hero)
        => hero.Health is { CurrentHP: > 0, IsDead: false } && hero.Conditions?.HasCondition(Condition.Unconscious) != true;

    /// <summary>Two d8 results that sum to the missing HP less 1, kept between 2 and 16.</summary>
    private static int[] HealDice(int missing)
    {
        int total = Math.Clamp(missing - 1, 2, 2 * HealDie);
        int first = Math.Min(HealDie, total - 1);
        return new[] { first, total - first };
    }
}
