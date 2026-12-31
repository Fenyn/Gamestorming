using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

/// <summary>The heroes' last steps before a picture opens: each walks to its <see cref="StandMark"/> and turns.</summary>
public partial class FieldScenes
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
            if (_actors.ActorNode(mark.HeroId) is not (PartyWalker or Follower) || _actors.ActorNode(mark.HeroId) is not { } hero) continue;
            var ahead = Flat(-mark.GlobalBasis.Z);
            if (_actors.WalkTo(hero, mark.GlobalPosition, ahead)) continue;
            FieldParty.Place(hero, mark.GlobalPosition);
            FieldActors.Turn(hero, ahead);
        }
        while (IsInstanceValid(this) && _actors.AnyWalks) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (IsInstanceValid(this)) await ToSignal(GetTree().CreateTimer(StandSeconds), SceneTreeTimer.SignalName.Timeout);
    }
}
