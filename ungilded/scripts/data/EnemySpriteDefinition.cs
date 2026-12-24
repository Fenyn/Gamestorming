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
    /// <summary>Optional run with the weapons put away. Missing art plays the walk faster.</summary>
    [Export] public StringName EaseRunAnimation { get; set; } = "";
    /// <summary>True when each at-ease clip is drawn from five sides, as clip_front, clip_front34,
    /// clip_side, clip_back34 and clip_back. The turned sides face screen right.</summary>
    [Export] public bool EaseViews { get; set; }
    /// <summary>Metres per second at which the walk and the run keep a planted foot in place.
    /// Zero leaves the pace to the walker.</summary>
    [Export] public float EaseMoveSpeed { get; set; }
    [Export] public float EaseRunSpeed { get; set; }

    private readonly System.Collections.Generic.Dictionary<(StringName, string), StringName> _viewClips = new();

    /// <summary>The name of <paramref name="clip"/> drawn from the side <paramref name="suffix"/> names.</summary>
    public StringName ViewClip(StringName clip, string suffix)
    {
        if (!_viewClips.TryGetValue((clip, suffix), out var name))
            _viewClips[(clip, suffix)] = name = clip + suffix;
        return name;
    }

    /// <summary>Optional resting clip while the creature's own light is extinguished.</summary>
    [Export] public StringName UnlitAnimation { get; set; } = "";
    /// <summary>Optional light and emissive overlay attached to this creature's body.</summary>
    [Export] public PackedScene? GlowScene { get; set; }
    /// <summary>Optional non-looping attack. Missing art uses the presenter's lunge.</summary>
    [Export] public StringName AttackAnimation { get; set; } = "";
    /// <summary>Zero-based contact frame; delay derives from the clip's FPS and frame holds.</summary>
    [Export] public int AttackImpactFrame { get; set; }
    [Export] public PackedScene? AttackEffect { get; set; }
    /// <summary>Clips for single Strikes and abilities. Anything without one plays the attack.</summary>
    [Export] public Godot.Collections.Array<EnemyActionClip> ActionClips { get; set; } = new();

    /// <summary>Optional rows for a body that spreads over its squares, such as a swarm. Each stands at its own
    /// depth, so a creature in those squares stands among them. <see cref="Frames"/> holds all rows in one
    /// picture, for portraits and sizes, and is not drawn on the board.</summary>
    [Export] public Godot.Collections.Array<EnemySpriteRow> Rows { get; set; } = new();

    /// <summary>Optional looping pose while the creature grabs or restrains someone. It stands in for the idle.</summary>
    [Export] public StringName HeldAnimation { get; set; } = "";
    /// <summary>Optional non-looping clip from the held pose back to rest.</summary>
    [Export] public StringName ReleaseAnimation { get; set; } = "";

    /// <summary>Optional id of an effect that recolours the body while it lasts, such as armour that turns black.
    /// Each colour of <see cref="CoatFrom"/> becomes the one at the same place in <see cref="CoatTo"/>, eight at most.</summary>
    [Export] public string CoatEffect { get; set; } = "";
    [Export] public Color[] CoatFrom { get; set; } = System.Array.Empty<Color>();
    [Export] public Color[] CoatTo { get; set; } = System.Array.Empty<Color>();
    /// <summary>Optional second set of pages for the time <see cref="CoatEffect"/> lasts, such as a body without its
    /// armour. A clip has the same name in both sets; one that is missing here plays from <see cref="Frames"/>.</summary>
    [Export] public SpriteFrames? CoatFrames { get; set; }

    /// <summary>See <see cref="EnemyActionClip.LeftPixels"/>.</summary>
    public int LeftPixels(StringName animation)
    {
        foreach (var clip in ActionClips) if (clip.Animation == animation) return clip.LeftPixels;
        return 0;
    }

    /// <summary>The clip of the first key the art has, or null.</summary>
    public EnemyActionClip? ActionClip(params string[] keys)
    {
        foreach (string key in keys)
            foreach (var clip in ActionClips)
                if (clip.Keys.Contains(key)) return clip;
        return null;
    }

    /// <summary>Optional non-looping throw for a bomb or a lobbed flask. Missing art uses the attack.</summary>
    [Export] public StringName ThrowAnimation { get; set; } = "";
    /// <summary>Zero-based frame of the throw in which the flask leaves the hand.</summary>
    [Export] public int ThrowReleaseFrame { get; set; }
    /// <summary>Middle of the flask as it leaves the hand, in the release frame (from the top left, unflipped).</summary>
    [Export] public Vector2I ThrowReleasePixel { get; set; }
    /// <summary>Optional non-looping reaction to a hit. Missing art uses the hurt shake.</summary>
    [Export] public StringName HurtAnimation { get; set; } = "";
    /// <summary>Optional looping picture of the body unconscious on the floor. Missing art keeps the stance.</summary>
    [Export] public StringName DownedAnimation { get; set; } = "";
    /// <summary>The same with open eyes, for a body that woke and has not stood up. Missing art uses the downed picture.</summary>
    [Export] public StringName DownedAwakeAnimation { get; set; } = "";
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
