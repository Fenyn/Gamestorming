using Godot;

namespace Ungilded.Data;

/// <summary>Artist-authored animation library and placement for a side-view unit: every enemy, and
/// the heroes whose folder holds one (<see cref="HeroSpriteMap.IsAuthored"/>).</summary>
[GlobalClass]
public partial class EnemySpriteDefinition : Resource
{
    [Export] public SpriteFrames? Frames { get; set; }
    [Export] public StringName IdleAnimation { get; set; } = "";
    /// <summary>Empty or unavailable means keep the idle clip while moving.</summary>
    [Export] public StringName MoveAnimation { get; set; } = "";
    /// <summary>Optional idle and walk with the weapons put away, for a body outside combat. Missing art uses
    /// the idle and move clips.</summary>
    [Export] public StringName EaseIdleAnimation { get; set; } = "";
    [Export] public StringName EaseMoveAnimation { get; set; } = "";
    /// <summary>Optional resting clip while the creature's own light is extinguished.</summary>
    [Export] public StringName UnlitAnimation { get; set; } = "";
    /// <summary>Optional light and emissive overlay attached to this creature's body.</summary>
    [Export] public PackedScene? GlowScene { get; set; }
    /// <summary>Optional non-looping attack. Missing art uses the presenter's lunge.</summary>
    [Export] public StringName AttackAnimation { get; set; } = "";
    /// <summary>Zero-based contact frame; delay derives from the clip's FPS and frame holds.</summary>
    [Export] public int AttackImpactFrame { get; set; }
    [Export] public PackedScene? AttackEffect { get; set; }
    /// <summary>Optional non-looping throw for a bomb or a lobbed flask. Missing art uses the attack.</summary>
    [Export] public StringName ThrowAnimation { get; set; } = "";
    /// <summary>Zero-based frame of the throw in which the flask leaves the hand.</summary>
    [Export] public int ThrowReleaseFrame { get; set; }
    /// <summary>Middle of the flask as it leaves the hand, in the release frame (from the top left, unflipped).</summary>
    [Export] public Vector2I ThrowReleasePixel { get; set; }
    /// <summary>Optional non-looping reaction to a hit. Missing art uses the hurt shake.</summary>
    [Export] public StringName HurtAnimation { get; set; } = "";
    [Export] public float PixelSize { get; set; } = 0.02f;
    [Export] public float FootMarginPixels { get; set; }
    /// <summary>Static sprite lift above its ground marker and shadow, in world metres.</summary>
    [Export] public float VisualElevationMetres { get; set; }
    /// <summary>Horizontal ground anchor in the unflipped frame, measured from its left edge.
    /// Negative uses the canvas center. Set explicitly when a long tail makes the canvas asymmetric.</summary>
    [Export] public float GroundAnchorX { get; set; } = -1f;
    [Export] public bool FacesRight { get; set; } = true;
    /// <summary>Head crop of the first idle frame for timeline tiles and unit cards. Empty uses the
    /// square at the top of the figure.</summary>
    [Export] public Rect2I FaceRect { get; set; }
    /// <summary>Whole-figure crop of the first idle frame for party chips. Empty uses the figure's
    /// opaque bounds.</summary>
    [Export] public Rect2I PortraitRect { get; set; }
    /// <summary>The free hand's pixel (from the top left, unflipped) in each frame of a clip, for a light
    /// the body carries. A clip left out has no hand of its own.</summary>
    [Export] public Godot.Collections.Dictionary<StringName, Vector2[]> HandPixels { get; set; } = new();

    /// <summary>Clips in which the free hand is on the far side of the body, so a light it carries draws behind the figure.</summary>
    [Export] public Godot.Collections.Array<StringName> HandBehindAnimations { get; set; } = new();

    /// <summary>The free hand's pixel in one frame, or null when the clip does not place it.</summary>
    public Vector2I? HandPixel(StringName clip, int frame)
        => HandPixels.TryGetValue(clip, out var hands) && frame >= 0 && frame < hands.Length ? (Vector2I)hands[frame] : null;
}
