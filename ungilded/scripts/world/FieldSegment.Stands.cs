using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.World;

/// <summary>The heroes' last steps before a picture opens: each walks to its <see cref="StandMark"/> and turns.</summary>
public partial class FieldSegment
{
    /// <summary>Seconds the heroes stand before the picture opens.</summary>
    [Export] public float StandSeconds { get; set; } = 0.6f;

    private readonly List<StandMark> _stands = new();

    public async Task StandForAsync(string beat)
    {
        if (await OpenSceneAsync(beat)) return;
        var marks = _stands.Where(m => IsInstanceValid(m) && m.Beat == beat).ToList();
        if (marks.Count == 0) return;
        foreach (var mark in marks)
        {
            if (ActorNode(mark.HeroId) is not (PartyWalker or Follower) || ActorNode(mark.HeroId) is not { } hero) continue;
            var ahead = Flat(-mark.GlobalBasis.Z);
            if (WalkTo(hero, mark.GlobalPosition, ahead)) continue;
            Place(hero, mark.GlobalPosition);
            Turn(hero, ahead);
        }
        while (IsInstanceValid(this) && _approaches.Count > 0) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (IsInstanceValid(this)) await ToSignal(GetTree().CreateTimer(StandSeconds), SceneTreeTimer.SignalName.Timeout);
    }
}
