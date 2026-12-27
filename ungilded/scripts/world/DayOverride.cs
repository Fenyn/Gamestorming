using System.Globalization;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Debug builds only: <c>-- day=0.7</c> on the command line fixes the time of day outside, 0 noon to 1 dusk.</summary>
public static class DayOverride
{
    private const string Key = "day=";

    /// <summary>The fixed time, or null to let the day pass.</summary>
    public static float? Share { get; set; } = OS.IsDebugBuild() ? Read() : null;

    private static float? Read() =>
        OS.GetCmdlineUserArgs().FirstOrDefault(a => a.StartsWith(Key)) is { } arg
        && float.TryParse(arg[Key.Length..], NumberStyles.Float, CultureInfo.InvariantCulture, out float share) ? Mathf.Clamp(share, 0f, 1f) : null;
}
