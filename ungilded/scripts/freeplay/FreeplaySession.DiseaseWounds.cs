using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Afflictions;
using PF2e.Utilities;
using Ungilded.Rules;

namespace Ungilded.Freeplay;

/// <summary>
/// A disease that deals persistent damage every hour keeps hurting a hero while the party
/// travels or rests. A hero with Medicine and a healer's toolkit then uses Treat Wounds on them: ten minutes of the span,
/// and no more than once an hour for each patient. Only HP lost in this span to such a disease calls for it, so damage from
/// a fight still waits for the player's own Treat Wounds.
/// </summary>
public sealed partial class FreeplaySession
{
    /// <summary>The hero whose own activity takes up the time that passes.</summary>
    private ICharacter? _busy;
    private readonly Dictionary<(ICharacter Healer, ICharacter Patient), (int Times, int Healed)> _care = new();

    private static bool HasHourlyDamage(ICharacter hero, bool now) => AfflictionRules.Active(hero).Any(state => now
        ? Hourly(state.Definition.StageAt(state.Stage))
        : state.Definition.Stages.Any(Hourly));

    private static bool Hourly(AfflictionStage? stage) => stage?.PersistentDamageEverySeconds > 0;

    /// <summary>Pairs each patient, worst loss first, with the free healer who heals the most on average.</summary>
    private List<(PF2eCharacter Healer, PF2eCharacter Patient)> DiseaseWoundCare(IReadOnlyDictionary<PF2eCharacter, int> hpAtStart)
    {
        var care = new List<(PF2eCharacter Healer, PF2eCharacter Patient)>();
        var patients = Heroes.Where(hero => !hero.Health.IsDead && HasHourlyDamage(hero, now: true)
                && _tolls.GetValueOrDefault(hero, []).Sum(toll => toll.Damage) > 0 && hero.Health.CurrentHP < hpAtStart[hero])
            .OrderByDescending(hero => hpAtStart[hero] - hero.Health.CurrentHP);
        foreach (var patient in patients.ToList())
        {
            var healer = Heroes.Where(hero => hero != _busy && CanAct(hero) && care.All(pair => pair.Healer != hero)
                    && TreatWoundsActivity.CanTreat(hero, patient, HealersToolkit.Carries(hero)))
                .OrderByDescending(hero => BestTreatment(hero).Healing).FirstOrDefault();
            if (healer != null) care.Add((healer, patient));
        }
        return care;
    }

    private void FinishDiseaseWoundCare(IEnumerable<(PF2eCharacter Healer, PF2eCharacter Patient)> care, long startedAtMinute)
    {
        foreach (var (healer, patient) in care)
        {
            if (!CanAct(healer)) continue;
            int before = patient.Health.CurrentHP;
            var result = TreatWoundsActivity.Complete(Exploration, healer, patient, BestTreatment(healer).DC, TreatWoundsActivity.Duration,
                startedAtMinute, HealersToolkit.Carries(healer));
            if (result.Refused) continue;
            var (times, healed) = _care.GetValueOrDefault((healer, patient));
            _care[(healer, patient)] = (times + 1, healed + patient.Health.CurrentHP - before);
        }
    }

    /// <summary>The DC with the most healing on average, a critical failure's 1d8 damage included.</summary>
    private static (int DC, double Healing) BestTreatment(ICharacter healer)
    {
        int bonus = SkillCalculator.CalculateSkillBonus(healer, Skill.Medicine);
        return TreatWoundsResolver.GetAvailableDCs(SkillCalculator.GetProficiency(healer, Skill.Medicine))
            .Select(dc => (dc, Enumerable.Range(1, 20).Average(d20 => DegreeOfSuccessCalculator.Calculate(d20, dc, bonus) switch
            {
                DegreeOfSuccess.CriticalFailure => -4.5,
                DegreeOfSuccess.Failure => 0.0,
                var degree => TreatWoundsResolver.PreviewHealing(healer, dc, degree).GetAverage(),
            }))).OrderByDescending(choice => choice.Item2).FirstOrDefault();
    }

    private void NoteCare()
    {
        foreach (var ((healer, patient), (times, healed)) in _care)
            _diseaseNews.Add($"{healer.Name} treated {patient.Name}{(times > 1 ? $" {times} times" : "")} · {healed:+0;-0;0} HP");
        _care.Clear();
    }
}
