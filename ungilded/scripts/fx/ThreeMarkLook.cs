using Godot;

namespace Ungilded.Fx;

public enum BodyMarkKind { None, Soot, Frost, Shock, Dust, Runs, Sheen, Drain, Sprouts, Waves, Cells, Cut, Prick }
public enum GroundMarkKind { None, Scorch, Frost, Burn, Cracks, Pool, Rays, Shade, Growth, Ripples, Swept, Flecks, Broken, Drips, Strands, Tiles, Motes, Spiral, Torn }
public enum MarkShape { Disc, Cone, Line, One }
/// <summary>Which colours a kind takes from the effect: its own ones, only the glow, or all of them.</summary>
public enum MarkTint { Own, Glow, All }

/// <summary>What one big effect leaves on the creatures it reached, on the light around it and on the floor.</summary>
[GlobalClass]
public partial class ThreeMarkLook : Resource
{
    /// <summary>The effect scenes (StockSpellFx.Family) it goes with.</summary>
    [Export] public string[] Families { get; set; } = System.Array.Empty<string>();
    /// <summary>Layers of the effect scene these marks take the place of.</summary>
    [Export] public string[] Replaces { get; set; } = System.Array.Empty<string>();
    /// <summary>Loose pieces of the effect scene that fly as uneven stone, by name with a star, and when they shrink: the start and how long it takes.</summary>
    [Export] public string Crumbles { get; set; } = "";
    [Export] public Vector2 CrumbleSeconds { get; set; } = new(0.4f, 0.3f);
    /// <summary>A wound: what it lets out depends on the creature.</summary>
    [Export] public bool Bleeds { get; set; }
    [Export] public MarkTint Tint { get; set; }
    /// <summary>0 for a slight effect to 2 for a big one. A slight mark never takes the place of a bigger one.</summary>
    [Export] public int Weight { get; set; } = 2;
    [Export] public MarkShape Shape { get; set; }
    /// <summary>Metres from the source to the far edge, before the effect's own scale.</summary>
    [Export] public float Reach { get; set; } = 4;
    /// <summary>How far before the effect's position the source stands, for a cone placed at its middle.</summary>
    [Export] public float SourceBehind { get; set; }
    /// <summary>It starts at a creature, which stays clean.</summary>
    [Export] public bool SourceIsCreature { get; set; }
    /// <summary>Seconds the effect takes to cross its reach.</summary>
    [Export] public float SweepSeconds { get; set; } = 0.15f;

    [ExportGroup("Subject")]
    [Export] public BodyMarkKind Body { get; set; }
    [Export] public Color BodyDark { get; set; } = Colors.Black;
    [Export] public Color BodyPale { get; set; } = Colors.White;
    [Export] public Color BodyGlow { get; set; } = Colors.White;
    [Export] public float BodyCover { get; set; } = 0.7f;
    /// <summary>Seconds to appear, to stay and to clear.</summary>
    [Export] public Vector3 BodySeconds { get; set; } = new(0.1f, 1.6f, 1.2f);
    [Export] public float BodyHeatSeconds { get; set; } = 0.8f;
    /// <summary>Seconds the body is a black shape with a bright edge at the first contact.</summary>
    [Export] public float FlashShapeSeconds { get; set; }

    [ExportGroup("Light")]
    [Export] public Gradient? LightColour { get; set; }
    /// <summary>Energy over the light's life.</summary>
    [Export] public Curve? LightEnergy { get; set; }
    [Export] public float LightPeak { get; set; } = 6;
    [Export] public float LightSeconds { get; set; } = 1.5f;
    [Export] public float LightRange { get; set; } = 9;
    [Export] public float LightHeight { get; set; } = 1.3f;
    /// <summary>Lights along a line. The first one casts the shadows.</summary>
    [Export] public int LightCount { get; set; } = 1;
    /// <summary>The light travels out to this share of the reach.</summary>
    [Export] public float LightTravel { get; set; }
    /// <summary>It throws no light: the lamps in range gutter, and LightEnergy is the share they keep.</summary>
    [Export] public bool Gutters { get; set; }

    [ExportGroup("Ground")]
    [Export] public GroundMarkKind Ground { get; set; }
    [Export] public Color GroundDark { get; set; } = Colors.Black;
    [Export] public Color GroundPale { get; set; } = Colors.White;
    [Export] public Color GroundGlow { get; set; } = Colors.White;
    [Export] public float GroundOpacity { get; set; } = 0.8f;
    [Export] public float GroundHeatSeconds { get; set; } = 2.5f;
    /// <summary>Seconds at full strength, seconds to turn faint, seconds it stays faint.</summary>
    [Export] public Vector3 GroundSeconds { get; set; } = new(5, 4, 20);
    [Export] public float FaintShare { get; set; } = 0.35f;
    [Export] public bool OnWater { get; set; }
    /// <summary>Pieces of floor thrown up that stay lying there.</summary>
    [Export] public int Rubble { get; set; }
}
