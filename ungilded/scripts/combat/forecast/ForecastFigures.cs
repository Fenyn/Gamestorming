using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Combat;

/// <summary>Short figures from a forecast for the prompts that show one beside a choice (a reaction Strike, the
/// weapon picker): the deciding roll's chance (or the attack bonus while the defence is masked) and the damage.</summary>
public static class ForecastFigures
{
    private const string AttackCaption = "Attack";
    private const string HitCaption = "Hit";

    public static IReadOnlyList<FigureView> Lead(Forecast forecast)
    {
        var figures = new List<FigureView>();
        if (forecast.Deciding is { } roll)
            figures.Add(roll.Chance is { } chance
                ? new FigureView(roll.Ledger.Side == RollSide.Attack ? HitCaption : roll.Label, ForecastText.Percent(chance))
                : new FigureView(roll.Ledger.Side == RollSide.Attack ? AttackCaption : roll.Label, ForecastText.Signed(roll.RollBonus)));
        if (forecast.Result is { Formula.Length: > 0 } result)
            figures.Add(new FigureView(result.RestCaption, result.Formula));
        return figures;
    }

    /// <summary>Every modifier and damage part of the forecast on one line, for a hover.</summary>
    public static string ModifierLine(Forecast forecast)
        => string.Join(" · ", forecast.Rolls.SelectMany(r => r.Ledger.Mods).Select(m => $"{m.Label} {ForecastText.Signed(m.Value)}")
            .Concat(forecast.Result?.Parts.Select(p => $"{p.Label} {p.Amount}") ?? Enumerable.Empty<string>()));
}
