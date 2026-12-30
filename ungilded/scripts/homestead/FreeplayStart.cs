using System;
using System.IO;
using System.Linq;
using Godot;
using Ungilded.Feedback;
using Ungilded.Freeplay;
using Ungilded.Story;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The way into Freeplay from the menus.</summary>
public static class FreeplayStart
{
    private const string HomesteadScene = "res://scenes/homestead/homestead.tscn";
    private const string SetupScene = "res://scenes/homestead/expedition.tscn";

    /// <summary>The file both scenes save to.</summary>
    private const string SaveFile = "user://homestead.json";

    /// <summary>The testers' build has no Freeplay scenes.</summary>
    public static bool InBuild => !TesterBuild.ForTester;

    /// <summary>The Prologue is finished, or there is a Freeplay game from before that was asked for, in play or set aside.</summary>
    public static bool IsOpen => InBuild && (Unlocks.Freeplay || HasPlayed);

    private static bool HasPlayed => Directory.EnumerateFiles(Path.GetDirectoryName(SavePath)!, Path.GetFileNameWithoutExtension(SavePath) + ".*").Any();

    /// <summary>What there is to continue.</summary>
    public static SaveFound Saved => HomesteadFile.Look(SavePath, out _);

    private static string SavePath => ProjectSettings.GlobalizePath(SaveFile);

    /// <summary>Set the saved game aside, if there is one, and start a new one with the making of the hero. Every new game from the
    /// menus starts here.</summary>
    /// <returns>False when the old save can't be moved. Nothing opens then.</returns>
    public static bool NewGame(PackedScene loadingScreen, SceneTree tree, string wayBack)
    {
        try
        {
            HomesteadFile.Replace(SavePath, line => GD.Print($"[Homestead] {line}"));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            GD.PushError($"[Homestead] {SavePath} cannot be set aside: {e.Message}");
            return false;
        }
        HomesteadStore.Forget();
        LoadingScreen.Change(loadingScreen, tree, SetupScene, wayBack);
        return true;
    }

    /// <summary>Open the saved game.</summary>
    /// <param name="wayBack">The scene to go back to when the load fails.</param>
    public static void Continue(PackedScene loadingScreen, SceneTree tree, string wayBack)
        => LoadingScreen.Change(loadingScreen, tree, AtHome() ? HomesteadScene : SetupScene, wayBack);

    /// <summary>The hero is made and no trip is under way. Otherwise the yard would only pass the player on to the setup screens.</summary>
    private static bool AtHome() => HomesteadFile.Look(SavePath, out var save) == SaveFound.Usable && save!.Roster is { Run: null, Own.Created: true };
}
