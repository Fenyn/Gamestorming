using Godot;

namespace Ungilded.World;

/// <summary>The key cue of a <see cref="FieldSegment"/>: the interact key over an interact exit or
/// an examined spot the leader stands on, and, after a use with no system behind it yet (a spot's
/// beat, a way out with no host), that use's id for a moment.</summary>
public partial class FieldSegment
{
    /// <summary>The key cue shown over an interact exit or an examined spot the leader stands on.</summary>
    [Export] public PackedScene? CueScene { get; set; }

    /// <summary>Metres above the floor the cue floats.</summary>
    [Export] public float CueHeight { get; set; } = 1.6f;

    /// <summary>Seconds a used spot's beat id stays over it.</summary>
    [Export] public float CueFlashSeconds { get; set; } = 1f;

    private InteractCue? _cue;
    private Node3D? _cueOver;

    /// <summary>The area the cue shows over, or null while it is hidden.</summary>
    public Node3D? CueOver => _cue?.Visible == true ? _cueOver : null;

    /// <summary>The text the cue shows, or "" while it is hidden.</summary>
    public string CueText => _cue?.Visible == true ? _cue.Text : "";

    private void AddCue()
    {
        if (CueScene == null) return;
        _cue = CueScene.Instantiate<InteractCue>();
        AddChild(_cue);
    }

    private void OnStanding(Node3D area, bool inside)
    {
        if (_cue == null) return;
        if (!inside)
        {
            if (area == _cueOver && !_cue.Flashing) _cue.Dismiss();
            return;
        }
        if (area is StorySpot spot && State.PlayedSpots.Contains((spot.ScreenId, spot.Id))) return;
        if (area is ScreenExit exit && LeaveShut(exit) && !ShutExitsSpeak) return;
        _cueOver = area;
        _cue.ShowKey(area.GlobalPosition + Vector3.Up * CueHeight);
    }

    /// <summary>Show <paramref name="text"/> where the cue stands for <see cref="CueFlashSeconds"/>.
    /// The text is an id for whoever is building the field, so a release build shows nothing.</summary>
    private void FlashCue(string text)
    {
        if (!OS.IsDebugBuild() || _cue == null || _cueOver == null) return;
        _cue.Flash(text, _cueOver.GlobalPosition + Vector3.Up * CueHeight, CueFlashSeconds);
    }

    /// <summary>Show a short state label ("Locked") over the area the cue stands on, for
    /// <see cref="CueFlashSeconds"/>.</summary>
    private void ShowLabel(string text)
    {
        if (_cueOver != null) ShowLabel(text, _cueOver.GlobalPosition);
    }

    private void ShowLabel(string text, Vector3 floor) =>
        _cue?.Flash(text, floor + Vector3.Up * CueHeight, CueFlashSeconds);

    private void HideCue() => _cue?.Dismiss();

    /// <summary>Hide the cue and forget the area it stood over, before that area is freed.</summary>
    private void ForgetCue()
    {
        HideCue();
        _cueOver = null;
    }
}
