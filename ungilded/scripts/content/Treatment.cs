using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;

namespace Ungilded.Content;

/// <summary>One use of Treat Wounds as its healer's feats make it. The menu prints it and <see cref="FieldActions"/> rolls it,
/// so a feat changes both here. The numbers are the engine's. The engine has no Continual Recovery yet.</summary>
/// <param name="Options">Assurance and Risky Surgery, for a healer who has them and chooses them. No hero does yet.</param>
public sealed record Treatment(ICharacter Healer, int Dc, TreatWoundsOptions Options)
{
    /// <summary>The trained DC, which every healer can attempt.</summary>
    public static Treatment By(ICharacter healer) => new(healer,
        TreatWoundsResolver.GetAvailableDCs(SkillCalculator.GetProficiency(healer, Skill.Medicine))[0],
        new TreatWoundsOptions { IgnoreImmunity = true });

    /// <summary>What joins the d20. Risky Surgery adds 2.</summary>
    public int Bonus => SkillCalculator.CalculateSkillBonus(Healer, Skill.Medicine) + (Options.RiskySurgery ? 2 : 0);

    /// <summary>Assurance's result, which needs no die, or null.</summary>
    public int? Fixed => Options.UseAssurance ? new AssuranceFeature(Skill.Medicine).GetAssuranceResult(Healer) : null;

    /// <summary>The healing of a success, which Risky Surgery makes a critical one.</summary>
    public DiceFormula Heals => TreatWoundsResolver.PreviewHealing(Healer, Dc,
        Options.RiskySurgery ? DegreeOfSuccess.CriticalSuccess : DegreeOfSuccess.Success, Options.UseMagicHands);

    /// <summary>Minutes before a patient can be treated again, counted from the start of the treatment.</summary>
    public long CooldownMinutes => TreatWoundsResolver.ImmunityMinutes;

    /// <summary>How many patients one use covers. The menu treats one, which is right until a hero has Ward Medic.</summary>
    public int Patients => WardMedicFeature.GetMaxTreatWoundsTargets(
        SkillCalculator.GetProficiency(Healer, Skill.Medicine), Healer.Features?.ActiveFeatures.OfType<WardMedicFeature>().Any() == true);
}
