using System.Linq;
using Godot;
using PF2e.Data;
using PF2e.Spellcasting.Afflictions;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Rules;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private static string TreatDiseaseTime => $"{(int)TreatDiseaseActivity.Duration.TotalHours} h";

    /// <summary>The party's diseases on the left, and the selected one's treatment on the right.</summary>
    public void ShowTreatDisease(string healerId)
    {
        if (Session.Progress.Run == null || Session.Heroes.FirstOrDefault(hero => hero.Id == healerId) is not { } healer) return;
        var cases = Session.Heroes.SelectMany(hero => TreatDiseaseActivity.Diseases(hero).Select(disease => (Patient: hero, Disease: disease))).ToArray();
        if (cases.Length == 0) { ShowRun(); return; }
        CampDetail(healer.Name, "Treat Disease"); _assembly.Stage.Focus(healerId); SetCampBack(ShowRun, "Back to run");
        var group = new ButtonGroup();
        var selected = cases.FirstOrDefault(c => !c.Disease.Treated);
        if (selected.Patient == null) selected = cases[0];
        foreach (var one in cases)
            _assembly.AddChoice(_assembly.Left, one.Patient.Name, AfflictionLabels.Name(one.Disease), one.Disease.Treated ? "Treated" : "",
                one == selected, group, () => Guard(() => { selected = one; Preview(); }));
        Preview();

        void Preview()
        {
            ClearCampPreview();
            var (patient, disease) = selected;
            CampHeading(_assembly.Right, patient.Name);
            CampFields(_assembly.Right, new("Disease", AfflictionLabels.Name(disease)), new("Effect", AfflictionLabels.Effect(disease)),
                new("Save", AfflictionLabels.Save(disease)), new("Next save", "In " + AfflictionLabels.Time(disease.Interval)));
            CampFields(_assembly.Right, new("Activity", TreatDiseaseTime),
                new("Check", $"Medicine {SkillCalculator.CalculateSkillBonus(healer, Skill.Medicine):+0;-0} vs DC {disease.DC}"),
                new("Critical success", $"{TreatDiseaseActivity.SaveBonus(DegreeOfSuccess.CriticalSuccess):+0} to the next save"),
                new("Success", $"{TreatDiseaseActivity.SaveBonus(DegreeOfSuccess.Success):+0} to the next save"),
                new("Critical failure", $"{TreatDiseaseActivity.SaveBonus(DegreeOfSuccess.CriticalFailure):+0;-0} to the next save"));
            bool busy = Session.Run.Defeated || Session.Run.Drafts.Count > 0 || Session.Run.Current != null && !Session.Run.CurrentResolved;
            Button(_assembly.Right, $"Treat · {TreatDiseaseTime}", () => { Session.TreatDisease(healerId, patient.Id, disease.Definition.Id); Save(); ShowRun(); },
                "The time passes before the check, so a save due sooner gets no bonus. A disease can be treated once between saves.",
                disabled: busy || !TreatDiseaseActivity.CanTreat(healer, patient, disease, HealersToolkit.Carries(healer)));
        }
    }
}
