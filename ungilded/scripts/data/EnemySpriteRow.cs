using Godot;

namespace Ungilded.Data;

/// <summary>One depth of a body that spreads over its squares (see <see cref="EnemySpriteDefinition.Rows"/>).</summary>
[GlobalClass]
public partial class EnemySpriteRow : Resource
{
    /// <summary>The part of the drawing at this depth: the clips and frame counts of the definition's own
    /// frames, on the same canvas.</summary>
    [Export] public SpriteFrames? Frames { get; set; }
    /// <summary>Metres from the middle of the body's space toward the camera at which this part stands.</summary>
    [Export] public float Forward { get; set; }
    [Export] public float FootMarginPixels { get; set; }
}
