using System;
using System.Linq;
using PF2e.RuleEvents.Features;

namespace Ungilded.Presets;

/// <summary>A sorcerer's bloodline, its sub-choice, and the saved signature spell id for each rank.</summary>
public sealed record SorcererChoice(string Bloodline, string? Choice, Func<int, string?>? Signature = null)
{
    public const string DefaultBloodline = "elemental";
    public const string DefaultChoice = "fire";
    public static readonly SorcererChoice Default = new(DefaultBloodline, DefaultChoice);

    /// <summary>The bloodline id, or elemental when the id is not a selectable bloodline.</summary>
    public string BloodlineId => SorcererBloodlineCatalog.Has(Bloodline) ? Bloodline : DefaultBloodline;

    /// <summary>The sub-choice id, or the bloodline's first option when the saved one does not belong to it.</summary>
    public string? ChoiceId
    {
        get
        {
            var choices = SorcererBloodlineCatalog.Choices(BloodlineId).ToArray();
            if (choices.Length == 0) return null;
            if (Choice != null && choices.Contains(Choice)) return Choice;
            return BloodlineId == DefaultBloodline ? DefaultChoice : choices[0];
        }
    }

    public SorcererBloodlineFeature CreateFeature() => SorcererBloodlineCatalog.Create(BloodlineId, ChoiceId);
}
