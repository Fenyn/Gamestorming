using System.Linq;
using Godot;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Rules;
using Ungilded.UI;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    public void ShowTreatWounds(string healerId)
    {
        if (Session.Progress.Run == null || Session.Heroes.FirstOrDefault(hero => hero.Id == healerId) is not { } healer) return;
        var dcs = TreatWoundsResolver.GetAvailableDCs(SkillCalculator.GetProficiency(healer, Skill.Medicine));
        if (dcs.Length == 0 || !HealersToolkit.Carries(healer)) return;
        CampDetail(healer.Name, "Treat Wounds"); _assembly.Stage.Focus(healerId); SetCampBack(ShowRun, "Back to run");
        var patients = new ButtonGroup(); var difficulties = new ButtonGroup(); int selectedDC = dcs[0];
        string selectedPatient = healerId; bool magic = true;
        foreach (var patient in Session.Heroes)
            _assembly.AddChoice(_assembly.Left, patient.Name, $"{patient.Health.CurrentHP}/{patient.Health.MaxHP} HP",
                TreatWoundsActivity.IsImmune(healer, patient) ? "Immune" : "", patient.Id == selectedPatient, patients,
                () => Guard(() => { selectedPatient = patient.Id; Preview(); }));
        Preview();
        void Preview()
        {
            ClearCampPreview(); var patient = Session.Heroes.First(hero => hero.Id == selectedPatient);
            CampHeading(_assembly.Right, patient.Name);
            CampFields(_assembly.Right, new("Activity", "10 min"), new("Check", "Medicine"), new("Immunity", "1 hour, including treatment"));
            CampFields(_assembly.Right, new DetailFieldValue("Success", TreatWoundsResolver.PreviewHealing(healer, selectedDC, DegreeOfSuccess.Success, magic).ToString()),
                new DetailFieldValue("Critical success", TreatWoundsResolver.PreviewHealing(healer, selectedDC, DegreeOfSuccess.CriticalSuccess, magic).ToString()));
            foreach (int dc in dcs)
            {
                int bonus = TreatWoundsResolver.GetFlatBonus(dc);
                _assembly.AddChoice(_assembly.Right, $"DC {dc}", bonus > 0 ? $"+{bonus} HP" : "", "", selectedDC == dc, difficulties,
                    () => Guard(() => { selectedDC = dc; Preview(); }));
            }
            if (healer.Features.ActiveFeatures.OfType<MagicHandsFeature>().Any())
                Button(_assembly.Right, $"Magic Hands: {(magic ? "On" : "Off")}", () => { magic = !magic; Preview(); });
            bool busy = Session.Run.Defeated || Session.Run.Drafts.Count > 0 || Session.Run.Current != null && !Session.Run.CurrentResolved;
            Button(_assembly.Right, "Treat · 10 min", () => { Session.TreatWounds(healerId, selectedPatient, selectedDC, magic); Save(); ShowRun(); },
                "A success removes wounded.",
                disabled: busy || !TreatWoundsActivity.CanTreat(healer, patient, HealersToolkit.Carries(healer)));
        }
    }
}
