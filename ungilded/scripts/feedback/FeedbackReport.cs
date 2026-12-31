using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;
using Godot;
using Ungilded.Combat;
using Ungilded.Story;

namespace Ungilded.Feedback;

/// <summary>One report, held in memory only. <paramref name="Facts"/> is the text of report.json, and <paramref name="Marked"/>
/// the picture with the tester's marks, or null when there are none.</summary>
public sealed record FeedbackReport(string Note, string Place, string Facts, string Log, Image Picture, Image? Marked)
{
    private const int LogLines = 300;
    private static readonly JsonSerializerOptions Json = new()
    {
        WriteIndented = true,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
        Encoder = System.Text.Encodings.Web.JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    };

    /// <summary>A tester's note with the picture, the place in the game, the PC's basics and the end of the log.</summary>
    public static FeedbackReport Of(string note, Image picture, Image? marked, SceneTree tree)
    {
        var facts = Gather(note, tree, out string place);
        return new FeedbackReport(note, place, JsonSerializer.Serialize(facts, Json), LogTail(), picture, marked);
    }

    private static Dictionary<string, object?> Gather(string note, SceneTree tree, out string place)
    {
        var scene = tree.CurrentScene;
        var story = scene as PrologueDirector;
        var party = (story?.LiveField as FieldStage)?.Segment.PartyPlace();
        var fight = scene?.FindChildren("*", "", true, false).OfType<CombatScene>().FirstOrDefault(c => c.Session != null);
        var camera = tree.Root.GetCamera3D();
        var window = DisplayServer.WindowGetSize();
        string sceneName = scene?.SceneFilePath.GetFile().GetBaseName() ?? "";
        place = string.Join(", ", new[]
        {
            sceneName, story?.BeatNow, party != null ? $"{party.Screen} ({party.X}, {party.Y})" : null, fight != null ? "in a fight" : null,
        }.Where(part => !string.IsNullOrEmpty(part)));
        return new()
        {
            ["note"] = note,
            ["time_utc"] = DateTime.UtcNow.ToString("yyyy-MM-dd HH:mm:ss"),
            ["version"] = TesterBuild.FullVersion,
            ["scene"] = sceneName,
            ["beat"] = story?.BeatNow,
            ["steps_done"] = story?.World.Steps?.Order().ToArray(),
            ["map"] = party?.Screen,
            ["tile"] = party != null ? new[] { party.X, party.Y } : null,
            ["facing"] = party != null ? new[] { party.FacingX, party.FacingY } : null,
            ["in_fight"] = fight != null,
            ["camera"] = camera != null ? new[] { camera.GlobalPosition.X, camera.GlobalPosition.Y, camera.GlobalPosition.Z } : null,
            ["seconds_since_start"] = Time.GetTicksMsec() / 1000,
            ["fps"] = Engine.GetFramesPerSecond(),
            ["os"] = $"{OS.GetName()} {OS.GetVersion()}",
            ["graphics_card"] = RenderingServer.GetVideoAdapterName(),
            ["graphics_api"] = RenderingServer.GetVideoAdapterApiVersion(),
            ["processor"] = OS.GetProcessorName(),
            ["window"] = new[] { window.X, window.Y },
            ["window_mode"] = DisplayServer.WindowGetMode().ToString(),
        };
    }

    private static string LogTail()
    {
        // A release build writes its log to disk when an error is printed.
        GD.PrintErr("[Feedback] A report is being made.");
        try
        {
            string path = ProjectSettings.GlobalizePath(ProjectSettings.GetSetting("debug/file_logging/log_path").AsString());
            using var file = new FileStream(path, FileMode.Open, System.IO.FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            using var reader = new StreamReader(file);
            return PrivateText.Scrub(string.Join('\n', reader.ReadToEnd().Split('\n').TakeLast(LogLines)));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException)
        {
            return $"No log ({e.GetType().Name}).";
        }
    }
}
