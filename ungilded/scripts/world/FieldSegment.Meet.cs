using System.Threading.Tasks;
using Godot;

namespace Ungilded.World;

/// <summary>The leader's walk to the one they are about to talk to (<see cref="TalkEntry.MeetAt"/>), before the text box opens.</summary>
public partial class FieldSegment
{
    private async Task MeetAsync()
    {
        if (_talk is not { Person: { } person } talk || talk.Entry.MeetAt.IsEmpty || Walker is not { } leader) return;
        if (Flat(person.GlobalPosition - leader.GlobalPosition).Length() <= talk.Entry.MeetWithin) return;
        bool there = false;
        _meets = true;
        FrameTalk(talk.Entry.FramesClose);
        _meets = false;
        if (!WalkToMark(leader.HeroId, talk.Entry.MeetAt, () => there = true)) return;
        while (!there && _approaches.ContainsKey(leader))
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
        }
    }
}
