using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Story;

namespace Ungilded.World;

/// <summary>What someone says, or what a thing shows, from one story step on. It repeats until a later entry takes over.</summary>
[GlobalClass]
public partial class TalkEntry : Resource
{
    /// <summary>The step that must be done. Empty: from the start.</summary>
    [Export] public string After { get; set; } = "";

    /// <summary>The lines. Empty only marks the steps below.</summary>
    [Export] public DialogueSequence? Sequence { get; set; }

    /// <summary>The step done as the lines begin, for something that changes under them, as a lid that opens.</summary>
    [Export] public string MarksFirst { get; set; } = "";

    /// <summary>The step done once the lines are over. A Prologue beat with this trigger plays next.</summary>
    [Export] public string Marks { get; set; } = "";

    /// <summary>Played straight after this one, before the player has the party back. Its <see cref="After"/> does not count. No Prologue beat
    /// starts from <see cref="Marks"/> then.</summary>
    [Export] public TalkEntry? Then { get; set; }

    /// <summary>Show the black bars, as a story beat does.</summary>
    [Export] public bool Bars { get; set; }

    /// <summary>The talk starts as the leader comes into the box, with no key cue.</summary>
    [Export] public bool StartsByItself { get; set; }

    /// <summary>The <see cref="WardPerson.PersonId"/> the talk is with, where it hangs on a thing or a trigger beside them. It
    /// waits until they are done with their <see cref="WardPerson.MovesAlong"/>.</summary>
    [Export] public StringName With { get; set; } = "";

    /// <summary>The party comes upon others who talk. Nobody turns to it until a cue of the lines does so.</summary>
    [Export] public bool Overheard { get; set; }

    /// <summary>Seconds before the first line, for what <see cref="MarksFirst"/> changes.</summary>
    [Export] public float LeadSeconds { get; set; }

    /// <summary>The <see cref="TalkMark"/> the leader walks to first, if they start farther than <see cref="MeetWithin"/> metres from the one
    /// they talk to. Empty: they stay where they are.</summary>
    [Export] public StringName MeetAt { get; set; } = "";
    [Export] public float MeetWithin { get; set; } = 1.5f;

    /// <summary>A story talk without the bars: the camera closes in on those who talk.</summary>
    [Export] public bool ClosesIn { get; set; }

    /// <summary>The camera closes in on those who talk: a story talk, or one whose lines, or those that follow at once, move it themselves.</summary>
    public bool FramesClose => Bars || ClosesIn || Sequence?.SetsView == true || Then?.FramesClose == true;

    /// <summary>False for an entry with nothing in it, which keeps a person or a thing silent from its step on.</summary>
    public bool Speaks => Sequence != null || Marks.Length > 0 || MarksFirst.Length > 0;

    /// <summary>The last of <paramref name="talks"/> whose step is done, or null when that one is silent.</summary>
    public static TalkEntry? Now(IEnumerable<TalkEntry> talks, WorldState state) =>
        talks.LastOrDefault(talk => state.StepDone(talk.After)) is { Speaks: true } entry ? entry : null;
}
