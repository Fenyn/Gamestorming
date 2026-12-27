using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>The line's text waits until everyone on the field has ended their walks and clips. It needs no <see cref="StageCue.Wait"/>.</summary>
[GlobalClass]
public partial class StillCue : StageCue
{
    /// <summary>Longest wait in seconds.</summary>
    [Export] public float AtMost { get; set; } = 25f;

    /// <summary>Metres to the camera for the wait, in a talk in a small room. 0 leaves the view as it is.</summary>
    [Export] public float ViewDistance { get; set; }

    /// <summary>Played once if the player presses the key during the wait, to shorten what goes on.</summary>
    [Export] public StageCue[] Hurry { get; set; } = [];

    /// <summary>Behind the black after the player presses the key: how everything stands at the end of what goes on. Empty: no cut.</summary>
    [Export] public StageCue[] CutTo { get; set; } = [];

    /// <summary>Seconds into the black and out of it, and in it.</summary>
    [Export] public float CutSeconds { get; set; } = 0.45f;
    [Export] public float DarkSeconds { get; set; } = 0.35f;

    /// <summary>A key press earlier than this belongs to the line before.</summary>
    [Export] public float CutAfter { get; set; } = 0.5f;

    /// <summary>Played once the wait is over. The text waits for those with <see cref="StageCue.Wait"/>.</summary>
    [Export] public StageCue[] Then { get; set; } = [];

    public override bool PlayOnField(IFieldCast cast) => true;
}
