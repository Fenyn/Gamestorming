using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Shows one picture of two people, such as a kiss or a hug, in place of the two. Nothing
/// changes while the <see cref="StoryCast"/> has no sprite for the picture.</summary>
[GlobalClass]
public partial class PairCue : StageCue
{
    /// <summary>The picture's row in the <see cref="StoryCast"/>.</summary>
    [Export] public StringName Pair { get; set; } = "";

    /// <summary>The two who are in the picture. They come back where they stood.</summary>
    [Export] public StringName First { get; set; } = "";
    [Export] public StringName Second { get; set; } = "";

    [Export] public Vector2I Tile { get; set; }

    /// <summary>Metres from the tile's centre along x and y to the middle between the two.</summary>
    [Export] public Vector2 Offset { get; set; }

    /// <summary>(1, 0) shows the picture as drawn, (-1, 0) flips it.</summary>
    [Export] public Vector2I Facing { get; set; } = new(1, 0);

    /// <summary>How long the picture stays. Zero keeps it until the next line.</summary>
    [Export] public float Seconds { get; set; }

    public override bool Passing => true;

    public override IEnumerable<StringName> People => [First, Second];

    public override Task Play(CutsceneSet set) => set.ShowPair(this);
}
