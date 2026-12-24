namespace Ungilded.UI;

/// <summary>PF2e's four degrees on a total: critical failure at DC-10 or lower, failure below the DC,
/// success from the DC, critical success from DC+10.</summary>
public static class DegreeZones
{
    public const int CriticalFailure = 0, Failure = 1, Success = 2, CriticalSuccess = 3;

    public static int Index(string degree) => degree switch
    {
        "CriticalSuccess" => CriticalSuccess,
        "Success" => Success,
        "Failure" => Failure,
        _ => CriticalFailure,
    };

    /// <summary>The zone that is good news for the party: an enemy roll reads mirrored.</summary>
    public static int ForParty(int zone, bool enemyRoll) => enemyRoll ? CriticalSuccess - zone : zone;
}
