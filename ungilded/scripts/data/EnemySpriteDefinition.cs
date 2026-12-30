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
    /// <summary>Seconds to cross one square in <see cref="MoveAnimation"/>, so a planted foot stays in place on the
    /// board. Zero uses the usual pace. A push never plays the walk and keeps the usual pace.</summary>
    [Export] public float MoveStepSeconds { get; set; }
    /// <summary>Clip that takes the place of <see cref="MoveAnimation"/> in deep water. Empty keeps the walk.</summary>
    [Export] public StringName SwimAnimation { get; set; } = "";
    /// <summary>Rows by which a flier is drawn higher in <see cref="MoveAnimation"/> than in the idle, for wings that beat
    /// down past its feet. The body rises and sinks by them over a moment.</summary>
    [Export] public int MoveRisePixels { get; set; }
    /// <summary>Optional non-looping clip from the walk to the idle. It starts from picture <see cref="StopFrom"/> of
    /// <see cref="MoveAnimation"/>, counted from 0, and a Stride is timed to end there.</summary>
    [Export] public StringName StopAnimation { get; set; } = "";
    [Export] public int StopFrom { get; set; }
    /// <summary>Optional non-looping clip in which the weapons go away at the start of a walk. It leads into picture
    /// <see cref="StowTo"/> of <see cref="MoveAnimation"/>, counted from 0, and runs backwards when the walk ends.</summary>
    [Export] public StringName StowAnimation { get; set; } = "";
    [Export] public int StowTo { get; set; }
    /// <summary>False for a body without weapons, which goes from the walk straight into <see cref="StowAnimation"/> backwards.</summary>
    [Export] public bool StowPauses { get; set; } = true;
    /// <summary>Optional clip of the body standing with its weapons away, shown for a moment after a walk before they come out.</summary>
    [Export] public StringName StowedAnimation { get; set; } = "";

    /// <summary>Optional walk with the weapons in hand, for a body in a fight. Its pictures keep the step of
    /// <see cref="MoveAnimation"/>, and the weapons then stay out on every walk.</summary>
    [Export] public StringName ReadyMoveAnimation { get; set; } = "";
    /// <summary>Non-looping clip from the idle into <see cref="ReadyMoveAnimation"/>, used as <see cref="StowAnimation"/> is.</summary>
    [Export] public StringName ReadyLinkAnimation { get; set; } = "";
    /// <summary>Optional looping run with the weapons in hand, drawn from the side, for a hero in a fight. It keeps a planted foot in
    /// place at <see cref="EaseRunSpeed"/>. The clip only has to be there. The torch and empty off hand endings work as on the walk.</summary>
    [Export] public StringName ReadyRunAnimation { get; set; } = "run_ready";
    /// <summary>True for a fighter without a weapon to put away, whose fight walk shows bare hands.</summary>
    public bool FightsBareHanded => !StowAnimation.IsEmpty && ReadyMoveAnimation.IsEmpty && AwayMoveAnimation.IsEmpty;
    /// <summary>Optional idle in a fight with the weapons away, or with empty hands for a body that has no place for its weapon.</summary>
    [Export] public StringName AwayAnimation { get; set; } = "";
    /// <summary>Optional walk that goes with <see cref="AwayAnimation"/>. Empty uses <see cref="MoveAnimation"/>.</summary>
    [Export] public StringName AwayMoveAnimation { get; set; } = "";
    /// <summary>Optional idle after the main weapon is gone from the body. What the other hand holds stays in it.</summary>
    [Export] public StringName LostAnimation { get; set; } = "";
    /// <summary>Optional walk that goes with <see cref="LostAnimation"/>.</summary>
    [Export] public StringName LostMoveAnimation { get; set; } = "";
    /// <summary>Optional idle with the main weapon gone and no weapon or shield in the other hand. Empty uses <see cref="LostAnimation"/>.</summary>
    [Export] public StringName BareAnimation { get; set; } = "";
    /// <summary>Optional walk that goes with <see cref="BareAnimation"/>.</summary>
    [Export] public StringName BareMoveAnimation { get; set; } = "";

    /// <summary>Ending of the walk, stow and stowed clips drawn with a torch arm raised, such as walk_torch.</summary>
    private const string TorchSuffix = "_torch";

    /// <summary><paramref name="clip"/> drawn with a torch arm raised, or the clip itself where the art has none.</summary>
    public StringName TorchClip(StringName clip)
        => !clip.IsEmpty && ViewClip(clip, TorchSuffix) is var torch && Frames?.HasAnimation(torch) == true ? torch : clip;
    /// <summary>Ending of the idle, <see cref="ReadyMoveAnimation"/> and <see cref="ReadyLinkAnimation"/> clips drawn without the shield or second weapon.</summary>
    [Export] public string OffHandEmptySuffix { get; set; } = "_offlost";
    /// <summary>The same clip with nothing in the off hand, or the clip itself without that art.</summary>
    public StringName OffHandEmptyClip(StringName clip)
        => !clip.IsEmpty && ViewClip(clip, OffHandEmptySuffix) is var empty && Frames?.HasAnimation(empty) == true ? empty : clip;
    /// <summary>Optional idle and walk with the weapons put away, for a body outside combat. Missing art uses
    /// the idle and move clips.</summary>
    [Export] public StringName EaseIdleAnimation { get; set; } = "";
    /// <summary>Optional stand and walk in place of <see cref="EaseIdleAnimation"/> and <see cref="EaseMoveAnimation"/> while no
    /// light is in the hand that carries one. A side without them keeps the usual clip.</summary>
    [Export] public StringName EaseEmptyAnimation { get; set; } = "";
    [Export] public StringName EaseEmptyMoveAnimation { get; set; } = "";
    /// <summary>Optional clip between the last step at ease and <see cref="EaseIdleAnimation"/>. It does not loop.</summary>
    [Export] public StringName EaseSettleAnimation { get; set; } = "";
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
    /// <summary>Optional walk while that light is out. Without it the creature moves in <see cref="UnlitAnimation"/>.</summary>
    [Export] public StringName UnlitMoveAnimation { get; set; } = "";
    /// <summary>Optional light and emissive overlay attached to this creature's body.</summary>
    [Export] public PackedScene? GlowScene { get; set; }
    /// <summary>Optional non-looping attack. Missing art uses the presenter's lunge.</summary>
    [Export] public StringName AttackAnimation { get; set; } = "";
    /// <summary>Zero-based contact frame; delay derives from the clip's FPS and frame holds.</summary>
    [Export] public int AttackImpactFrame { get; set; }
    [Export] public PackedScene? AttackEffect { get; set; }
    /// <summary>Seconds in which the sway of the idle runs back to picture 1 before a strike, from the far end of the loop.
    /// The blow lands that much later. Zero starts the strike at once.</summary>
    [Export] public float StrikeEaseSeconds { get; set; }
    /// <summary>True when each body starts the idle at another picture as it appears.</summary>
    [Export] public bool SwaysApart { get; set; }
    /// <summary>Strikes that <see cref="AttackAnimation"/> does not show, as slugs. They use the presenter's lunge.</summary>
    [Export] public string[] PlainStrikes { get; set; } = System.Array.Empty<string>();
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

    /// <summary>Colours of the pages that show as drawn without any light on them, such as eyes in a dark hood. Four at most.</summary>
    [Export] public Color[] UnlitColours { get; set; } = System.Array.Empty<Color>();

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
    /// <summary>Optional non-looping fall from the stance to the downed picture, played in a fight. Missing art lies down at once.</summary>
    [Export] public StringName DropAnimation { get; set; } = "";
    /// <summary>The downed picture with open eyes, for a body that woke and has not stood up. Missing art uses the downed picture.</summary>
    [Export] public StringName DownedAwakeAnimation { get; set; } = "";
    /// <summary>Optional clip from the awake picture to standing, played once at ease. Missing art stands at once.</summary>
    [Export] public StringName RiseAnimation { get; set; } = "";
    [Export] public float PixelSize { get; set; } = 0.02f;
    [Export] public float FootMarginPixels { get; set; }
    /// <summary>Clips whose pictures have more rows under the feet than <see cref="FootMarginPixels"/>, and how many more. Such
    /// pictures are taller than those of the clips that are not named here.</summary>
    [Export] public Godot.Collections.Dictionary<StringName, int> LowerRows { get; set; } = new();
    /// <summary>Static sprite lift above its ground marker and shadow, in world metres.</summary>
    [Export] public float VisualElevationMetres { get; set; }
    /// <summary>Horizontal ground anchor in the unflipped frame, measured from its left edge.
    /// Negative uses the canvas center. Set explicitly when a long tail makes the canvas asymmetric.</summary>
    [Export] public float GroundAnchorX { get; set; } = -1f;
    [Export] public bool FacesRight { get; set; } = true;
    /// <summary>Where a rider sits, in the first idle frame (from the top left, unflipped). Zero uses the top of the
    /// body's middle.</summary>
    [Export] public Vector2I SaddlePixel { get; set; }
    /// <summary>Draw the rider over this body, because a mane or a wing covers the saddle.</summary>
    [Export] public bool RiderInFront { get; set; }
    /// <summary>Head crop of the first idle frame for timeline tiles and unit cards. Empty uses the
    /// square at the top of the figure.</summary>
    [Export] public Rect2I FaceRect { get; set; }
    /// <summary>Whole-figure crop of the first idle frame for party chips. Empty uses the figure's
    /// opaque bounds.</summary>
    [Export] public Rect2I PortraitRect { get; set; }
    /// <summary>The mouth in the first idle frame (from the top left, unflipped), where a breath or a shout leaves a body that
    /// has no clip of its own for it. Zero uses a share of the body's height.</summary>
    [Export] public Vector2I MouthPixel { get; set; }
    /// <summary>The hand, staff or horn a spell leaves, in the first idle frame. Zero uses <see cref="HandPixels"/>, then a
    /// share of the body's height.</summary>
    [Export] public Vector2I CastPixel { get; set; }
    /// <summary>The free hand's pixel (from the top left, unflipped) in each frame of a clip, for a light
    /// the body carries. A clip left out has no hand of its own.</summary>
    [Export] public Godot.Collections.Dictionary<StringName, Vector2[]> HandPixels { get; set; } = new();

    /// <summary>Clips in which the free hand is on the far side of the body, so a light it carries draws behind the figure.</summary>
    [Export] public Godot.Collections.Array<StringName> HandBehindAnimations { get; set; } = new();

    /// <summary>The same for single pictures of a clip, from 0.</summary>
    [Export] public Godot.Collections.Dictionary<StringName, int[]> HandBehindPictures { get; set; } = new();

    /// <summary>The free hand's pixel in one frame, or null when the clip does not place it.</summary>
    public Vector2I? HandPixel(StringName clip, int frame)
        => HandPixels.TryGetValue(clip, out var hands) && frame >= 0 && frame < hands.Length ? (Vector2I)hands[frame] : null;
}
