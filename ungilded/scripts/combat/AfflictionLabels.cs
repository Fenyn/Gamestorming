using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Spellcasting.Afflictions;

namespace Ungilded.Combat;

/// <summary>A poison, disease or curse as the player reads it: its name and stage, what the stage does and the next save.</summary>
public static class AfflictionLabels
{
    /// <summary>The affliction a condition mark stands for; null for any other condition.</summary>
    public static AfflictionState? Of(ConditionInstance instance)
        => instance.Definition.CustomEffects?.OfType<AfflictionState>().FirstOrDefault(s => !s.Removed);

    /// <summary>"Putrid Plague, stage 2".</summary>
    public static string Name(AfflictionState state) => $"{state.Definition.Name}, stage {state.Stage}";

    /// <summary>"Sickened 1".</summary>
    public static string Effect(AfflictionState state)
    {
        if (state.OnsetPending) return "No effect yet";
        string text = state.Definition.StageAt(state.Stage)?.Description ?? "";
        return text.Length == 0 ? "No effect" : char.ToUpperInvariant(text[0]) + text[1..];
    }

    /// <summary>"Next save in 14 h", or when the first stage starts.</summary>
    public static string NextSave(AfflictionState state)
        => state.OnsetPending ? $"Starts in {Time(state.Onset)}" : $"Next save in {Time(state.Interval)}";

    /// <summary>The check: "Fortitude DC 14", with what Treat Disease gives the next one.</summary>
    public static string Save(AfflictionState state)
        => $"{state.Definition.Save} DC {state.DC}" + (state.TreatmentBonus != 0 ? $", {state.TreatmentBonus:+0;-0} from Treat Disease" : "");

    /// <summary>The hover: the stage's effect, the save, and the damage that healing can't restore.</summary>
    public static string Hover(AfflictionState state)
        => $"{Effect(state)}. {NextSave(state)}, {Save(state)}."
            + (state.UnhealableDamage > 0 ? $" {state.UnhealableDamage} HP can't be healed until it is cured." : "")
            + (Holds(state, Condition.Sickened) ? " Retching doesn't help." : "")
            + (Holds(state, Condition.Unconscious) ? " No one can wake the sleeper." : "");

    private static bool Holds(AfflictionState state, Condition condition)
        => !state.OnsetPending && state.Definition.HeldUntilCured.Contains(condition)
            && state.Definition.StageAt(state.Stage)?.Conditions.Any(c => c.Condition == condition) == true;

    /// <summary>The diseases on <paramref name="creature"/> that last beyond a fight, one line each.</summary>
    public static IReadOnlyList<AfflictionState> Lasting(ICharacter creature)
        => AfflictionRules.Active(creature).Where(s => !s.MovesInRounds || s.Definition.Tag == PF2e.Data.AfflictionTag.Disease).ToArray();

    public static string Time(double seconds)
    {
        if (seconds >= AfflictionTime.Hour) return $"{(int)Math.Ceiling(seconds / AfflictionTime.Hour)} h";
        if (seconds >= AfflictionTime.Minute) return $"{(int)Math.Ceiling(seconds / AfflictionTime.Minute)} min";
        int rounds = Math.Max(1, (int)Math.Ceiling(seconds / AfflictionTime.Round));
        return rounds == 1 ? "1 round" : $"{rounds} rounds";
    }
}
