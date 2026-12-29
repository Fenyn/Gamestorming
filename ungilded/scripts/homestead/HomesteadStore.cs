using System;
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

    public HomesteadStore(string dataFile, string tripFile, string buildingFile, string saveFile)
    {
        _path = ProjectSettings.GlobalizePath(saveFile);
        Rules = TripRules.Parse(Godot.FileAccess.GetFileAsString(tripFile));
        State = new HomesteadState(FarmData.Parse(Godot.FileAccess.GetFileAsString(dataFile), Godot.FileAccess.GetFileAsString), Rules, BuildingData.Parse(Godot.FileAccess.GetFileAsString(buildingFile)));
        try
        {
            var save = HomesteadFile.Read(_path, out string? problem);
            if (problem != null) GD.PushError($"[Homestead] {problem}");
            if (save != null) State.Restore(save);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            _keeps = false;
            GD.PushError($"[Homestead] {_path} cannot be opened, so this visit is not saved: {e.Message}");
        }
    }

    public TripRules Rules { get; }
    public HomesteadState State { get; }

    public void Save()
    {
        if (!_keeps) return;
        try
        {
            HomesteadFile.Write(_path, State.ToSave());
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            GD.PushError($"[Homestead] {_path} cannot be written: {e.Message}");
        }
    }
}
