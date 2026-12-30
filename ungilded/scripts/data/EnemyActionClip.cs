using Godot;

namespace Ungilded.Data;

/// <summary>One creature clip for named Strikes or abilities.</summary>
[GlobalClass]
public partial class EnemyActionClip : Resource
{
    /// <summary>Starts the key of a clip only a ranged Strike plays, for a weapon that is also a melee Strike.</summary>
    public const string RangedPrefix = "ranged/";

    /// <summary>The key of the clip of every ranged Strike without one of its own.</summary>
    public const string AnyRanged = RangedPrefix + "any";

    /// <summary>The key of the clip of every melee Strike without one of its own.</summary>
    public const string AnyMelee = "melee/any";

    /// <summary>The key of the clip that plays when a weapon was reloaded.</summary>
    public const string Reload = "used/reload";

    /// <summary>The key of the clip of every spell. Its contact frame lets the spell go.</summary>
    public const string Cast = "cast/any";

    /// <summary>Starts the key of a Strike's clip while the creature holds someone, so the grip stays closed.</summary>
    public const string HeldPrefix = "held/";

    /// <summary>Starts the key of the clip that plays while an ability moves the creature. It may loop.</summary>
    public const string MovePrefix = "move/";

    /// <summary>Starts the key of a Strike's clip inside an ability, so a leap ends in its own hit.
    /// A number at the end names one Strike of a flurry: "strike/claw-frenzy/2".</summary>
    public const string StrikePrefix = "strike/";

    /// <summary>Starts the key of the clip that ends an ability's move, back to rest.</summary>
    public const string EndPrefix = "end/";

    /// <summary>Starts the key of the first half of a change of shape, on the sprite it leaves. The folder it goes to follows: "into/wolf_base".</summary>
    public const string IntoPrefix = "into/";

    /// <summary>Starts the key of the second half, on the sprite it arrives in. The folder it left follows: "out-of/werewolf".</summary>
    public const string OutOfPrefix = "out-of/";

    /// <summary>Strike names as slugs ("tail", "acid-spit", "ranged/spear", "held/jaws"), ability ids ("grab", "constrict")
    /// and the parts of an ability ("move/pounce", "strike/pounce", "end/devour-all").</summary>
    [Export] public Godot.Collections.Array<string> Keys { get; set; } = new();
    [Export] public StringName Animation { get; set; } = "";
    /// <summary>A second clip with the same contact frame that takes turns with <see cref="Animation"/>, such as a kick after a punch.</summary>
    [Export] public StringName Alternate { get; set; } = "";
    /// <summary>Zero-based contact frame.</summary>
    [Export] public int ImpactFrame { get; set; }
    /// <summary>For a dodge: the contact frame stays up until the blow it answers is swung, however long the roll takes.</summary>
    [Export] public bool WaitsForBlow { get; set; }
    /// <summary>The creature comes into view in this clip, so an unseen one stays unseen until it starts.</summary>
    [Export] public bool Reveals { get; set; }
    /// <summary>The creature's glow is spent in this clip, so it rests in its unlit picture afterwards.</summary>
    [Export] public bool PutsOutGlow { get; set; }
    /// <summary>For a clip that plays inside a tree or an object: metres the body comes toward the camera, out of the thing that hides it. It keeps its place on screen.</summary>
    [Export] public float OutInFront { get; set; }
    /// <summary>Seconds the last picture stays up after the clip, for a body that vanishes into what it became.</summary>
    [Export] public float HoldSeconds { get; set; }
    /// <summary>For a move clip: seconds to cross one square, so a slow walk keeps its feet in place. 0 is the usual pace.</summary>
    [Export] public float StepSeconds { get; set; }
    /// <summary>For a mount: how far the rider's seat is from its place on the rest page, in pixels, for each frame.</summary>
    [Export] public Godot.Collections.Array<Vector2I> SaddleShift { get; set; } = new();
    /// <summary>One swing for all targets of the ability: only its first Strike plays the clip.</summary>
    [Export] public bool OneSwing { get; set; }
    [Export] public PackedScene? Effect { get; set; }
    /// <summary>Columns this clip's pages have in front of the first column of the rest page, for a tail that reaches back.</summary>
    [Export] public int LeftPixels { get; set; }
    /// <summary>A <see cref="Ungilded.Fx.SpriteThrow"/> that leaves the body on the contact frame.</summary>
    [Export] public PackedScene? Projectile { get; set; }
    /// <summary>Where the projectile, breath, shout or gaze of this clip leaves the body, in pixels of the contact frame
    /// (from the top left, unflipped). Zero uses the body's own mouth or hand.</summary>
    [Export] public Vector2I ReleasePixel { get; set; }
    /// <summary>Where the light of a spell gathers before the contact frame. Zero uses <see cref="ReleasePixel"/>.</summary>
    [Export] public Vector2I GatherPixel { get; set; }
}
