using System.Text.RegularExpressions;

namespace Ungilded.UI;

/// <summary>The words for the engine's four degrees. The engine writes them as enum names ("CriticalFailure").</summary>
public static class DegreeWords
{
    private static readonly Regex Name = new(@"\bCritical(Success|Failure)\b");

    /// <summary>The short result on the panel and in the log: "Crit miss", "Fail".</summary>
    public static string Short(string degree, bool attack) => degree switch
    {
        "CriticalSuccess" => attack ? "Crit" : "Crit success",
        "Success" => attack ? "Hit" : "Success",
        "CriticalFailure" => attack ? "Crit miss" : "Crit fail",
        _ => attack ? "Miss" : "Fail",
    };

    /// <summary>The result in full: "CRITICAL MISS".</summary>
    public static string Full(string degree, bool attack) => degree switch
    {
        "CriticalSuccess" => attack ? "CRITICAL HIT" : "CRITICAL SUCCESS",
        "Success" => attack ? "HIT" : "SUCCESS",
        "CriticalFailure" => attack ? "CRITICAL MISS" : "CRITICAL FAILURE",
        _ => attack ? "MISS" : "FAILURE",
    };

    /// <summary>An engine line with every degree name in it as words: "critical failure".</summary>
    public static string InText(string line) => Name.Replace(line, name => $"critical {name.Groups[1].Value.ToLowerInvariant()}");
}
