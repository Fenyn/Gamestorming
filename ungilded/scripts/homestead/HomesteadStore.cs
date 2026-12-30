using System;
using System.Collections.Generic;
using System.IO;
using Godot;
using Ungilded.Freeplay;

namespace Ungilded.Homestead;

/// <summary>The homestead's state and the file it lives in, for the yard and for the trips.</summary>
public sealed class HomesteadStore
{
    private readonly string _path;

    /// <summary>False when the file is there but shut, so nothing may be written over it.</summary>
    private readonly bool _keeps = true;

    /// <summary>The last write failed, and the player has been told.</summary>
    private bool _failing;

    private const string TripEnded = "The trip could not go on · its finds are home";

    /// <summary>What went wrong with the save and no screen has shown yet. The scene that finds it can close before it shows anything.</summary>
    private static readonly List<string> Notices = new();

    /// <summary>The game as it was when its last write failed. The yard and the trips hand the game over in the file, so without this the
    /// next scene would open an older one.</summary>
    private static (string Path, string Text, bool Keeps)? _unwritten;

    /// <summary>A new game starts, so what could not be written is no longer wanted.</summary>
    public static void Forget() => _unwritten = null;

    public HomesteadStore(string dataFile, string tripFile, string buildingFile, string saveFile)
    {
        _path = ProjectSettings.GlobalizePath(saveFile);
        Rules = TripRules.Parse(Godot.FileAccess.GetFileAsString(tripFile));
        var farm = FarmData.Parse(Godot.FileAccess.GetFileAsString(dataFile), Godot.FileAccess.GetFileAsString);
        var buildings = BuildingData.Parse(Godot.FileAccess.GetFileAsString(buildingFile));
        var repair = SaveRepair.None;
        HomesteadState? saved = null;
        try
        {
            HomesteadState Use(HomesteadSave save)
            {
                var state = new HomesteadState(farm, Rules, buildings);
                var resets = state.Restore(save, line => GD.PushWarning($"[Homestead] save repair: {line}"));
                foreach (string reset in resets) GD.PushError($"[Homestead] {reset}");
                if (resets.Count > 0)
                {
                    if (HomesteadFile.KeepCopy(_path) is { } copy) GD.PushWarning($"[Homestead] the save before the resets is {copy}");
                    if (state.EndedTrip) Notices.Add(TripEnded);
                    if (resets.Count > (state.EndedTrip ? 1 : 0)) Notices.Add("Damaged save · the broken part was reset");
                }
                return state;
            }
            if (_unwritten is { } kept && kept.Path == _path) (saved, _keeps, _failing) = (Use(HomesteadFile.Parse(kept.Text)), kept.Keeps, true);
            else saved = HomesteadFile.Load(_path, Use, line => GD.PushError($"[Homestead] {line}"), out repair);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            _keeps = false;
            GD.PushError($"[Homestead] {_path} cannot be opened, so this visit is not saved: {e.Message}");
            Notices.Add("Can't open the save · this game will not be saved");
        }
        State = saved ?? new HomesteadState(farm, Rules, buildings);
        if (repair == SaveRepair.None) return;
        Notices.Add(repair == SaveRepair.OlderSave ? "Damaged save · the one before it is open" : "Damaged save · this is a new game");
        GD.PushWarning($"[Homestead] save repair: {repair}");
        if (saved == null) Save();
    }

    public TripRules Rules { get; }
    public HomesteadState State { get; }

    /// <summary>What the player should know about the save, once, or null.</summary>
    public static string? TakeNotice()
    {
        if (Notices.Count == 0) return null;
        string text = string.Join(" · ", Notices);
        Notices.Clear();
        return text;
    }

    /// <summary>Write the save. A write that fails is logged each time and shown the first time.</summary>
    public void Save()
    {
        try
        {
            string text = HomesteadFile.Text(State.ToSave());
            _unwritten = (_path, text, _keeps);
            if (!_keeps) return;
            HomesteadFile.Write(_path, text);
            _unwritten = null;
            _failing = false;
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] {_path} cannot be written: {e}");
            if (!_failing) Notices.Add("Could not save the game");
            _failing = true;
        }
    }

    /// <summary>The trip under way can't go on. Keep a copy of the save that still has it.</summary>
    public void KeepTrip()
    {
        Notices.Add(TripEnded);
        try
        {
            if (HomesteadFile.KeepCopy(_path) is { } kept) GD.PushWarning($"[Homestead] the save with the trip is {kept}");
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            GD.PushError($"[Homestead] {_path} cannot be copied: {e.Message}");
        }
    }
}
