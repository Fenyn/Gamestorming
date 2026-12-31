using System;
using System.Linq;
using System.Text.Json;
using Godot;

namespace Ungilded.Feedback;

/// <summary>The build's version, and where feedback goes. The tester export writes both into the pack
/// (addons/tester_export). A debug build reads it from the file when it sends.</summary>
public static class TesterBuild
{
    private const string BuildFile = "res://tester_build.json";
    private static readonly Lazy<Uri?> PackAddress = new(() => ReadPack("address") is { } address ? Parse(address) : null);
    private static readonly Lazy<string?> Commits = new(() => ReadPack("commit") is { } commit ? $"{commit}, Core {ReadPack("core")}" : null);

    /// <summary>The project's version, with "debug" after it in a debug build.</summary>
    public static string Version =>
        ProjectSettings.GetSetting("application/config/version").AsString() + (OS.IsDebugBuild() ? " debug" : "");

    /// <summary>The version with the Ungilded and Pf2e.Core commits the build was made from. "+" after a commit means it also had changes
    /// that were not committed. A run from the editor has no commits.</summary>
    public static string FullVersion => Commits.Value is { } commits ? $"{Version} ({commits})" : Version;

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

    private static string? ReadPack(string entry)
    {
        if (!FileAccess.FileExists(BuildFile)) return null;
        try
        {
            using var build = JsonDocument.Parse(FileAccess.GetFileAsString(BuildFile));
            return build.RootElement.TryGetProperty(entry, out var value) ? value.GetString() : null;
        }
        catch (Exception e)
        {
            GD.PushError($"[Feedback] The build file cannot be read ({e.GetType().Name}).");
            return null;
        }
    }
}
