using System.Collections.Generic;
using System.Linq;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Spellcasting.Afflictions;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Rules;

namespace Ungilded.Freeplay;

/// <summary>Diseases that last days stay with the party between fights. Time on the map moves them, a hero can treat them,
/// and the notice line says what changed.</summary>
public sealed partial class FreeplaySession
{
    private string _notice = "";
    private readonly List<string> _diseaseNews = new();

    /// <summary>What just happened. Changes in the party's diseases since the last notice follow the text it is set to.</summary>
    public string Notice
    {
        get => _notice;
        private set
        {
            if (_notice.Length == 0 || !value.StartsWith(_notice, System.StringComparison.Ordinal)) Died = "";
            _notice = string.Join(" · ", _diseaseNews.Prepend(value).Where(text => text.Length > 0));
            _diseaseNews.Clear();
        }
    }

    /// <summary>Sickened: "You can't willingly ingest anything, including elixirs and potions."</summary>
    public static bool CanDrink(PF2eCharacter hero) => CanAct(hero) && !hero.Conditions.HasCondition(Condition.Sickened);

    /// <summary>A hero spends 8 hours on one disease of a party member (Core's <see cref="TreatDiseaseActivity"/>).</summary>
    public bool TreatDisease(string healerId, string patientId, string diseaseId)
    {
        var healer = Heroes.FirstOrDefault(hero => hero.Id == healerId); var patient = Heroes.FirstOrDefault(hero => hero.Id == patientId);
        if (healer == null || patient == null || Run.Defeated || Run.Drafts.Count > 0 || Run.Current != null && !Run.CurrentResolved
            || AfflictionRules.Find(patient, diseaseId) is not { } disease
            || !TreatDiseaseActivity.CanTreat(healer, patient, disease, HealersToolkit.Carries(healer))) return false;
        var time = TreatDiseaseActivity.Duration;
        var resting = BeginIdleRest(healer);
        AdvanceClock(time); AdvanceEquipmentTime(time);
        if (Run.Defeated) { Capture(); Notice = "Party defeated"; return true; }
        var result = TreatDiseaseActivity.Complete(Exploration, healer, patient, disease, time, HealersToolkit.Carries(healer));
        EndIdleRest(resting, time);
        Notice = result.Refused ? "Treatment interrupted"
            : $"{healer.Name} treated {patient.Name} · {(result.SaveBonus == 0 ? "No bonus" : $"{result.SaveBonus:+0;-0} to the next save")}";
        Capture(); return !result.Refused;
    }

    private readonly Dictionary<ICharacter, PersistentDamageToll[]> _tolls = new();

    private void NotePersistentDamage(IEnumerable<PersistentDamageToll> tolls)
    {
        foreach (var toll in tolls) _tolls[toll.Creature] = _tolls.GetValueOrDefault(toll.Creature, []).Append(toll).ToArray();
    }

    /// <summary>One line for each hero persistent damage hurt: what it lost, and who ended it.</summary>
    private void NoteTolls()
    {
        foreach (var (hero, tolls) in _tolls)
        {
            int lost = tolls.Sum(toll => toll.Damage);
            var helpers = tolls.SelectMany(toll => toll.EndedBy).Distinct().Select(helper => helper.Name).ToArray();
            bool bleed = tolls.SelectMany(toll => toll.Types).All(type => type == PF2e.Data.DamageType.Bleed);
            string what = bleed ? "bleeding" : "persistent damage";
            string help = helpers.Length == 0 ? "" : $"{string.Join(" and ", helpers)} stopped {(bleed ? "the bleeding" : "it")}";
            if (lost > 0) _diseaseNews.Add($"{hero.Name} lost {lost} HP to {what}{(help == "" ? "" : ", " + help)}");
            else if (help != "") _diseaseNews.Add($"{hero.Name}: {help}");
        }
        _tolls.Clear();
    }

    private Dictionary<PF2eCharacter, Dictionary<string, (string Name, int Stage)>> DiseaseStages()
        => Heroes.Where(hero => !hero.Health.IsDead).ToDictionary(hero => hero, hero => TreatDiseaseActivity.Diseases(hero)
            .ToDictionary(state => state.Definition.Id, state => (state.Definition.Name, state.Stage)));

    /// <summary>Notes each disease whose stage time has changed.</summary>
    private void NoteDiseases(Dictionary<PF2eCharacter, Dictionary<string, (string Name, int Stage)>> before)
    {
        foreach (var (hero, stages) in before)
            foreach (var (id, (name, stage)) in stages)
                if (hero.Health.IsDead) _diseaseNews.Add($"{hero.Name} died with {name}");
                else if (AfflictionRules.Find(hero, id) is not { } now) _diseaseNews.Add($"{hero.Name} recovered from {name}");
                else if (now.Stage != stage) _diseaseNews.Add($"{hero.Name}: {AfflictionLabels.Name(now)}");
    }
}
