using System;

namespace Ungilded.Combat;

/// <summary>How the forecast writes its numbers: "40%", "6–16".</summary>
public static class ForecastText
{
    public static string Range(int min, int max) => min == max ? $"{min}" : $"{min}–{max}";

    public static string Percent(float value) => $"{(int)Math.Round(value)}%";

    /// <summary>"+2", "-1", "0".</summary>
    public static string Signed(int value) => value.ToString("+0;-0;0");
}
