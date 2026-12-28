using System;
using System.Linq;
using System.Text.Json;
using Godot;

namespace Ungilded.Feedback;

/// <summary>The build's version, and where feedback goes. The tester export writes the address into the pack
/// (addons/tester_export). A debug build reads it from the file when it sends.</summary>
public static class TesterBuild
{
    private const string BuildFile = "res://tester_build.json";
    private static readonly Lazy<Uri?> PackAddress = new(ReadPack);

    /// <summary>The project's version, with "debug" after it in a debug build.</summary>
    public static string Version =>
        ProjectSettings.GetSetting("application/config/version").AsString() + (OS.IsDebugBuild() ? " debug" : "");

    /// <summary>Exported with the preset for testers. A debug run with "-- --tester" counts as one.</summary>
    public static bool ForTester => OS.HasFeature("tester") || (OS.IsDebugBuild() && OS.GetCmdlineUserArgs().Contains("--tester"));

    /// <summary>Never log or show it: whoever has it can post to the channel.</summary>
    internal static Uri? Address => DebugAddress() ?? PackAddress.Value;

    private static Uri? DebugAddress()
    {
#if DEBUG
        const string file = "G:/ungilded_tester_webhook.txt";
        if (OS.IsDebugBuild() && System.IO.File.Exists(file)) return Parse(System.IO.File.ReadAllText(file));
#endif
        return null;
    }

    private static Uri? Parse(string address)
        => Uri.TryCreate(address.Trim(), UriKind.Absolute, out var uri) && uri.Scheme == Uri.UriSchemeHttps ? uri : null;

    private static Uri? ReadPack()
    {
        if (!FileAccess.FileExists(BuildFile)) return null;
        try
        {
            using var build = JsonDocument.Parse(FileAccess.GetFileAsString(BuildFile));
            return Parse(build.RootElement.GetProperty("address").GetString() ?? "");
        }
        catch (Exception e)
        {
            GD.PushError($"[Feedback] The build file cannot be read ({e.GetType().Name}).");
            return null;
        }
    }
}
