using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;

namespace Ungilded.Story.Cutscene;

/// <summary>Walks an actor from where it stands through <see cref="Path"/>, one tile after another,
/// facing each step. Diagonal steps are allowed.</summary>
[GlobalClass]
public partial class WalkCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>The tiles to walk through, in order, ending where the actor stops. A creature wider
    /// than one tile walks the low corner of its space through them.</summary>
    [Export] public Array<Vector2I> Path { get; set; } = new();

    /// <summary>The way in metres on the set's floor, for a walk that has to miss furniture. It replaces <see cref="Path"/>
    /// and <see cref="EndOffset"/>.</summary>
    [Export] public Array<Vector2> Points { get; set; } = new();

    /// <summary>Metres from the last tile's centre along x and y where the actor stops.</summary>
    [Export] public Vector2 EndOffset { get; set; }

    /// <summary>Direction to face after the last step. Zero keeps the last step's direction.</summary>
    [Export] public Vector2I EndFacing { get; set; }

    /// <summary>Seconds per tile. Zero uses the actor's own pace.</summary>
    [Export] public float SecondsPerTile { get; set; }

    /// <summary>The clip to walk with, played as authored. Empty, or art without it, walks with the art's own.</summary>
    [Export] public StringName Clip { get; set; } = "";

    /// <summary>Hold the facing the actor has when the walk starts, as in a step back.</summary>
    [Export] public bool KeepFacing { get; set; }

    public override IEnumerable<StringName> People => [Actor];

    public override Task Play(CutsceneSet set)
    {
        if (Points.Count > 0)
        {
            var way = Points.Select(p => new Vector2I(Mathf.FloorToInt(p.X), Mathf.FloorToInt(p.Y)))
                .Zip(Points, (tile, p) => new ActorStep(tile, new Vector3(p.X, set.SurfaceY(tile), p.Y))).ToList();
            return set.Actor(Actor).Walk(way, EndFacing, SecondsPerTile, KeepFacing, Clip);
        }
        var steps = Path.Select(tile => set.Step(Actor, tile)).ToList();
        if (steps.Count > 0) steps[^1] = steps[^1] with { World = steps[^1].World + new Vector3(EndOffset.X, 0f, EndOffset.Y) };
        return set.Actor(Actor).Walk(steps, EndFacing, SecondsPerTile, KeepFacing, Clip);
    }
}
