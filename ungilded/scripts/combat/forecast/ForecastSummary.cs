namespace Ungilded.Combat;

/// <summary>What the board card and its tags print of a <see cref="Forecast"/>: one chance, one outcome, one bonus.</summary>
public static class ForecastSummary
{
    /// <summary>The deciding roll's chance, "?" while masked, or null when nothing rolls.</summary>
    public static string? Chance(Forecast forecast)
        => forecast.Deciding is not { } roll ? null : roll.Chance is { } chance ? ForecastText.Percent(chance) : BestiaryGate.Hidden;

    /// <summary>The damage or healing range, else the effect, else nothing.</summary>
    public static string Outcome(Forecast forecast)
        => forecast.Result is not { } result ? ""
            : result is { DamageMin: { } min, DamageMax: { } max } ? ForecastText.Range(min, max) : result.Effect ?? "";

    /// <summary>The actor's bonus on an attack or a check, or the DC of a save.</summary>
    public static string Bonus(Forecast forecast)
        => forecast.Deciding is not { } roll ? "" : roll.Ledger.Side == RollSide.Save ? roll.DefenceText : ForecastText.Signed(roll.RollBonus);

    /// <summary>"Reflex DC 24" for a save, "Attack +14" for a roll of the actor's.</summary>
    public static string RollLine(Forecast forecast)
        => forecast.Deciding is not { } roll ? ""
            : $"{BonusLabel(forecast)} {Bonus(forecast)}";

    /// <summary>"Reflex DC" for a save, "Attack" for a roll of the actor's.</summary>
    public static string BonusLabel(Forecast forecast)
        => forecast.Deciding is not { } roll ? "" : roll.Ledger.Side == RollSide.Save ? roll.Ledger.DefenceLabel : roll.Ledger.RollLabel;

    /// <summary>"4–24 damage", "5–12 healing", or the effect alone, which says what it is.</summary>
    public static string OutcomeLine(Forecast forecast)
        => forecast.Result is { DamageMin: not null, DamageMax: not null } result
            ? $"{Outcome(forecast)} {result.RestCaption.ToLowerInvariant()}" : Outcome(forecast);

    /// <summary>The acting creature's chance of a critical, which on a save is the target's critical failure. Null when it is
    /// masked or cannot happen.</summary>
    public static string? Crit(Forecast forecast)
    {
        if (forecast.Deciding is not { Chance: not null, Bands: { } bands } roll) return null;
        float chance = roll.Ledger.Side == RollSide.Save ? bands.CritFailure : bands.CritSuccess;
        return chance >= 0.5f ? ForecastText.Percent(chance) : null;
    }

    public static bool Heals(Forecast forecast) => forecast.Result?.RestCaption == ForecastBuilder.HealingCaption;

    /// <summary>Immune to the action, or known to take none of its damage with no other effect.</summary>
    public static bool Immune(Forecast forecast)
        => forecast.Result is { } result && (result.Effect == ForecastBuilder.ImmuneLabel
            || result is { DamageMax: 0, LabelStrip: false });
}
