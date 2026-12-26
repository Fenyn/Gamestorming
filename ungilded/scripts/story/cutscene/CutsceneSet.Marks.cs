using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Cues that start on a frame of a clip.</summary>
public partial class CutsceneSet
{
    /// <summary>Start each of <paramref name="marks"/> as <paramref name="clip"/> reaches its frame. Ends with the clip, or when
    /// the actor takes up something else first.</summary>
    public async Task FollowMarks(CutsceneActor actor, StringName clip, IReadOnlyList<PoseMark> marks)
    {
        var ahead = marks.Where(m => m.Frame >= 0).OrderBy(m => m.Frame).ToList();
        int lines = _linesPlayed;
        while (IsInstanceValid(this) && IsInsideTree() && lines == _linesPlayed && actor.IsPosing(clip))
        {
            while (ahead.Count > 0 && ahead[0].Frame <= actor.Sprite.DrawnFrame)
            {
                PlayAlong(ahead[0].Cues);
                ahead.RemoveAt(0);
            }
            if (actor.Sprite.ClipOver) break;
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        if (!IsInstanceValid(this) || !IsInsideTree() || lines != _linesPlayed || !(actor.Sprite.ClipOver || actor.Sprite.HeldPose.IsEmpty)) return;
        foreach (var mark in marks.Where(m => m.Frame < 0)) PlayAlong(mark.Cues);
    }
}
