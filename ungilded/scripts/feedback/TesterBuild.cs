using System;
using System.Text.Json;
using Godot;

namespace Ungilded.Feedback;

/// <summary>What the tester export writes into the pack (addons/tester_export): the build's version and where
/// feedback goes. Any other build has no such file: version "dev" and no address.</summary>
public static class TesterBuild
{
    private const string BuildFile = "res://tester_build.json";
    private static readonly Lazy<(string Version, Uri? Address)> Build = new(Read);

    public static string Version => Build.Value.Version;

    /// <summary>Never log or show it: whoever has it can post to the channel.</summary>
    internal static Uri? Address => Build.Value.Address;

    private static (string, Uri?) Read()
    {
        if (!FileAccess.FileExists(BuildFile)) return ("dev", null);
        try
        {
            using var build = JsonDocument.Parse(FileAccess.GetFileAsString(BuildFile));
            string address = build.RootElement.GetProperty("address").GetString() ?? "";
            return (build.RootElement.GetProperty("version").GetString() ?? "",
                Uri.TryCreate(address, UriKind.Absolute, out var uri) && uri.Scheme == Uri.UriSchemeHttps ? uri : null);
        }
        catch (Exception e)
        {
            GD.PushError($"[Feedback] The build file cannot be read ({e.GetType().Name}).");
            return ("unknown", null);
        }
    }
}
