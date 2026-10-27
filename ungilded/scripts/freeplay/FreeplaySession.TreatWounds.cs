using System.Linq;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Rules;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    public bool TreatWounds(string healerId, string patientId, int dc, bool magicHands = true)
    {
        var healer = Heroes.FirstOrDefault(hero => hero.Id == healerId); var patient = Heroes.FirstOrDefault(hero => hero.Id == patientId);
        if (healer == null || patient == null || Run.Defeated || Run.Drafts.Count > 0 || Run.Current != null && !Run.CurrentResolved
            || !TreatWoundsActivity.CanTreat(healer, patient, HealersToolkit.Carries(healer))
            || !TreatWoundsResolver.GetAvailableDCs(SkillCalculator.GetProficiency(healer, Skill.Medicine)).Contains(dc)) return false;
        long started = Run.Hours * 60L + Run.PreparationMinutes;
        var time = TreatWoundsActivity.Duration; int before = patient.Health.CurrentHP;
        AdvanceClock(time); AdvanceEquipmentTime(time);
        var result = TreatWoundsActivity.Complete(Exploration, healer, patient, dc, time, started, HealersToolkit.Carries(healer), magicHands);
        if (Heroes.All(hero => hero.Health.CurrentHP <= 0)) Run.Defeated = true;
        int change = patient.Health.CurrentHP - before;
        Notice = result.Refused ? "Treatment interrupted" : $"{healer.Name} treated {patient.Name} · {change:+0;-0;0} HP";
        Capture(); return !result.Refused;
    }
}
