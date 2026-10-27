using System.Collections.Generic;
using System.Linq;
using Ungilded.Combat;

namespace Ungilded.Dev;

/// <summary>Spike reads of a typed <see cref="Forecast"/>: a roll by label, the chance as the card prints it,
/// every ledger modifier and every damage part as "Label value" text.</summary>
internal static class ForecastProbe
{
    public static RollStep? Roll(Forecast? forecast, string label) => forecast?.Rolls.FirstOrDefault(r => r.Label == label);

    /// <summary>"40%", or "?" while masked; "" when the roll is missing.</summary>
    public static string Chance(RollStep? step)
        => step == null ? "" : step.Chance is { } c ? ForecastText.Percent(c) : BestiaryGate.Hidden;

    public static IReadOnlyList<LedgerMod> Mods(Forecast? forecast)
        => forecast?.Rolls.SelectMany(r => r.Ledger.Mods).ToList() ?? new List<LedgerMod>();

    public static IReadOnlyList<LedgerMod> Mods(RollStep? step) => step?.Ledger.Mods ?? new List<LedgerMod>();

    public static IEnumerable<string> ModTexts(IEnumerable<LedgerMod> mods) => mods.Select(m => $"{m.Label} {ForecastText.Signed(m.Value)}");

    public static IReadOnlyList<string> PartTexts(Forecast? forecast)
        => forecast?.Result?.Parts.Select(p => $"{p.Label} {p.Amount}").ToList() ?? new List<string>();

    public static string Describe(Forecast? forecast)
        => forecast == null ? "none"
            : $"{forecast.Action} → {forecast.Target}: " + string.Join(" | ", forecast.Rolls.Select(r => $"{r.Label} {r.DefenceText} {Chance(r)}"))
              + (forecast.Result is { } res ? $" | {res.RestCaption} {(res.DamageMin is { } lo ? ForecastText.Range(lo, res.DamageMax ?? lo) : res.Effect)}" : "")
              + (forecast.Warnings.Count > 0 ? " | " + string.Join(", ", forecast.Warnings.Select(w => w.Text)) : "");
}
