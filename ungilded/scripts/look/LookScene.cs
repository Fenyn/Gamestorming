using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Look;

/// <summary>
/// Root of one lighting setup (<c>scenes/looks/*.tscn</c>): the WorldEnvironment with its camera
/// attributes, the key light and the post layer (grain, vignette) are authored children, tuned in
/// the editor. This node only switches the setup on and off and fits the authored fog to the
/// board size.
///
/// A world has one active environment. A host that hands the stage to another scene's look (a
/// dungeon-hosted fight) turns its own look off with <see cref="SetActive"/>.
/// </summary>
[Tool]
public partial class LookScene : Node3D
{
    [Export] public WorldEnvironment Environment { get; set; } = null!;

    /// <summary>The drawn part of <see cref="Post"/>, for looks that blend into each other.</summary>
    [Export] public CanvasItem? PostOverlay { get; set; }

    /// <summary>A soft light on the sprites alone, so people stand out a little from the ground at night.</summary>
    [Export] public DirectionalLight3D? PeopleLight { get; set; }

    /// <summary>Colour and strength of the far light the friend's lantern sheds in the open under this look. Black for a
    /// look the lantern stays out in.</summary>
    [Export] public Color OpenLantern { get; set; } = Colors.Black;

    /// <summary>Screen overlay drawn over the 3D view and under the HUD. A CanvasLayer ignores the
    /// visibility of a 3D parent, so it is switched explicitly.</summary>
    [Export] public CanvasLayer? Post { get; set; }

    /// <summary>Board size, in tiles, the fog density was authored against. A larger board is
    /// framed from further out, so its fog is thinned by the same ratio.</summary>
    [Export] public float FogReferenceBoardTiles { get; set; } = 14f;

    /// <summary>Floor on that thinning. Past it the board reads as unfogged and loses the depth cue.</summary>
    [Export] public float FogScaleMin { get; set; } = 0.8f;

    /// <summary>Volumetric fog on the environment, so lights show a haze in the air. Off by default:
    /// its cost is not yet measured.</summary>
    [Export] public bool VolumetricFog { get; set; }

    /// <summary>Volumetric fog density while <see cref="VolumetricFog"/> is on.</summary>
    [Export(PropertyHint.Range, "0,0.1,0.001")] public float VolumetricFogDensity { get; set; } = 0.008f;

    /// <summary>How far terrain outside the board loses its colour, 0..1.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float HaloDesaturate { get; set; }

    /// <summary>How far terrain outside the board darkens, 0..1.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float HaloDarken { get; set; }

    /// <summary>Metres past the board edge over which the halo treatment reaches full strength.</summary>
    [Export] public float HaloFalloffMetres { get; set; } = 6f;

    /// <summary>Metres past the board's west edge that keep their light, for a side open to the day.</summary>
    [Export] public float LitWestMetres { get; set; }

    /// <summary>Metres per second the water's flow mask scrolls along a board's authored flow. 0
    /// keeps the water shader's default scroll.</summary>
    [Export] public float WaterFlowSpeed { get; set; }

    /// <summary>Metres per second the sludge ripple drifts along a board's authored flow. 0 is a
    /// standing ripple.</summary>
    [Export] public float SludgeFlowSpeed { get; set; }

    /// <summary>Props this look places on each board, or null for none.</summary>
    [Export] public LookDressing? Dressing { get; set; }

    /// <summary>The trees of this look, in place of the stage's own mixes. Empty keeps the stage's.</summary>
    [Export] public PackedScene[] HaloTreeScenes { get; set; } = Array.Empty<PackedScene>();
    [Export] public float[] HaloTreeWeights { get; set; } = Array.Empty<float>();
    [Export] public float[] HaloTreeMinRings { get; set; } = Array.Empty<float>();
    [Export] public PackedScene[] BoardTreeScenes { get; set; } = Array.Empty<PackedScene>();

    /// <summary>Great trees that stand in this look, by the board's own metres. The blocked tiles under one get no tree of
    /// their own.</summary>
    [Export] public Ungilded.Props.TreeProp[] OwnTrees { get; set; } = Array.Empty<Ungilded.Props.TreeProp>();

    /// <summary>Tiles round the board, counted from its corner, that stay without a tree so the fight camera sees in.</summary>
    [Export] public Godot.Collections.Array<Rect2I> NoTrees { get; set; } = new();

    /// <summary>True for a tile inside one of <see cref="NoTrees"/>.</summary>
    public bool StaysClear(int x, int y) => NoTrees.Any(r => r.HasPoint(new Vector2I(x, y)));

    /// <summary>Metres from the foot of one of <see cref="OwnTrees"/> to the middle of the tiles it stands on.</summary>
    private const float OwnTreeReach = 1.2f;

    /// <summary>True for a board tile one of <see cref="OwnTrees"/> stands on.</summary>
    public bool StandsAt(int x, int y) => OwnTrees.Any(t => new Vector2(t.Position.X - x - 0.5f, t.Position.Z - y - 0.5f).Length() < OwnTreeReach);

    /// <summary>The rules light level where none of the dressing's lights reach. Darkness unless
    /// the look declares otherwise: an open-air look in daylight declares bright light.</summary>
    [Export] public PF2e.Data.LightLevel AmbientLight { get; set; } = PF2e.Data.LightLevel.Darkness;

    /// <summary>The cool light that keeps unlit stone readable.</summary>
    [Export] public DirectionalLight3D? KeyLight { get; set; }

    /// <summary>The key light's energy on a battle board no torch lights (<see cref="TorchMode.RulesOnly"/>).</summary>
    [Export] public float LanternKeyEnergy { get; set; } = 0.3f;

    /// <summary>Raise the key light for a board only the party's lantern lights, or put it back.</summary>
    public void LightForLantern(bool lanternOnly)
    {
        if (KeyLight == null) return;
        _authoredKey ??= KeyLight.LightEnergy;
        _boardKey = lanternOnly ? LanternKeyEnergy : _authoredKey.Value;
        KeyLight.LightEnergy = _boardKey;
    }

    /// <summary>The key light's energy while a camera flight crosses a floor no torch lights.</summary>
    [Export] public float FlightKeyEnergy { get; set; } = 0.6f;

    /// <summary>Blend the key light from the board's own energy (0) to <see cref="FlightKeyEnergy"/> (1).</summary>
    public void LightForFlight(float share)
    {
        if (KeyLight == null) return;
        if (_authoredKey == null) LightForLantern(false);
        KeyLight.LightEnergy = Mathf.Lerp(_boardKey, FlightKeyEnergy, share);
    }

    private float? _authoredKey;
    private float _boardKey;

    /// <summary>Dress a freshly built board with this look's props.</summary>
    public void Dress(DressingContext context) => Dressing?.Dress(context, HaloShade);

    /// <summary><see cref="Dress"/> in steps (<see cref="Ungilded.Terrain.StagedWork"/>).</summary>
    public IEnumerable<Func<bool>?> DressSteps(DressingContext context) =>
        Dressing?.DressSteps(context, HaloShade) ?? Enumerable.Empty<Func<bool>?>();

    /// <summary>Remove the props of the last <see cref="Dress"/>.</summary>
    public void Undress() => Dressing?.Clear();

    /// <summary>Tint on unit sprites under this look, over the light they take from the scene.</summary>
    [Export] public Color SpriteTint { get; set; } = Colors.White;

    /// <summary>The <see cref="SpriteTint"/> of the look switched on last, white when none is on. A
    /// world has one active look, so tokens read it when they spawn instead of each host passing its
    /// look down. Only the look that set it may clear it.</summary>
    public static Color ActiveSpriteTint => _tintOwner?.SpriteTint ?? Colors.White;

    /// <summary>How strongly the key light rims the edge of a sprite it stands behind or beside. 0 for a look with none.</summary>
    [Export] public float KeyRim { get; set; }

    /// <summary>The <see cref="KeyRim"/> of the look switched on last.</summary>
    public static float ActiveKeyRim => _tintOwner?.KeyRim ?? 0f;

    /// <summary>How strong the sun is under the look switched on last: the weakest channel of its key light, so a blue moon and a low red sun count for little.</summary>
    public static float ActiveSun => _tintOwner?.KeyLight is { } key ? key.LightEnergy * Weakest(key.LightColor.SrgbToLinear()) : 0f;

    private static float Weakest(Color light) => Mathf.Min(light.R, Mathf.Min(light.G, light.B));

    /// <summary>Share of the ambient light the sprites take, 0..1. Below 1 a body away from the lamps sinks into the dusk.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float SpriteAmbient { get; set; } = 1f;

    /// <summary>The <see cref="SpriteAmbient"/> of the look switched on last.</summary>
    public static float ActiveSpriteAmbient => _tintOwner?.SpriteAmbient ?? 1f;

    /// <summary>Share of the lamps' light the sprites take, 0..1.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float SpriteLamps { get; set; } = 1f;

    /// <summary>The <see cref="SpriteLamps"/> of the look switched on last.</summary>
    public static float ActiveSpriteLamps => _tintOwner?.SpriteLamps ?? 1f;

    private static LookScene? _tintOwner;

    /// <summary>Shader global names, declared in project.godot and read by look_halo.gdshaderinc.</summary>
    public const string HaloGlobal = "look_halo";
    public const string BoardRectGlobal = "look_board_rect";

    private Godot.Environment? _authored;
    private CameraAttributes? _authoredAttributes;
    private float _authoredFogDensity;

    public override void _ExitTree()
    {
        if (_tintOwner == this) _tintOwner = null;
    }

    public override void _Ready()
    {
        _authored = Environment.Environment;
        // The camera rig moves the blur at run time, so it gets a copy: the scene's own resource is shared.
        if (Environment.CameraAttributes is { } shared && !Ungilded.Terrain.EditorAuthoring.IsAuthored(this)) Environment.CameraAttributes = (CameraAttributes)shared.Duplicate();
        _authoredAttributes = Environment.CameraAttributes;
        _authoredFogDensity = _authored?.FogDensity ?? 0f;
        if (_authored != null && VolumetricFog && !Ungilded.Terrain.EditorAuthoring.IsAuthored(this))
        {
            _authored.VolumetricFogEnabled = true;
            _authored.VolumetricFogDensity = VolumetricFogDensity;
        }
        if (!Ungilded.Terrain.EditorAuthoring.IsAuthored(this)) SteadyShadows();
        // A look opened or placed in the editor stays inert; a terrain preview's look runs.
        if (Visible && !Ungilded.Terrain.EditorAuthoring.IsAuthored(this)) ApplyHalo(true);
    }

    /// <summary>Show or hide the whole setup. Off, the environment slots are empty so another
    /// WorldEnvironment in the world takes over.</summary>
    public void SetActive(bool active)
    {
        FinishBlend();
        Visible = active;
        Environment.Environment = active ? _authored : null;
        Environment.CameraAttributes = active ? _authoredAttributes : null;
        if (Post != null) Post.Visible = active;
        ApplyHalo(active);
    }

    /// <summary>Brightness for halo scenery standing <paramref name="metres"/> outside the board,
    /// matching the terrain shading of look_halo.gdshaderinc.</summary>
    public float HaloShade(float metres) =>
        1f - HaloDarken * Mathf.SmoothStep(0f, Mathf.Max(HaloFalloffMetres, 0.01f), metres);

    /// <summary>True while this look has the halo treatment switched on.</summary>
    public bool HaloOn { get; private set; }

    private void ApplyHalo(bool active)
    {
        if (active) _tintOwner = this;
        else if (_tintOwner == this) _tintOwner = null;
        bool on = HaloOn = active && (HaloDesaturate > 0f || HaloDarken > 0f);
        RenderingServer.GlobalShaderParameterSet(HaloGlobal,
            new Vector4(HaloDesaturate, HaloDarken, HaloFalloffMetres, on ? 1f : 0f));
    }

    /// <summary>Haze that begins <paramref name="begin"/> metres from the camera and hides <paramref name="share"/> of what
    /// stands <paramref name="end"/> metres off or more, in place of the authored fog.</summary>
    public void HazeFrom(float begin, float end, float share)
    {
        if (_authored == null) return;
        _authored.FogMode = Godot.Environment.FogModeEnum.Depth;
        _authored.FogDepthBegin = begin;
        _authored.FogDepthEnd = end;
        _authored.FogDensity = share;
    }

    /// <summary>Thin the authored fog for a board of the given tile size. Never thickens: the
    /// authored density is already the worst case.</summary>
    public void FitBoard(int width, int height)
    {
        if (_authored == null) return;
        _authored.FogDensity = _authoredFogDensity * Mathf.Clamp(
            FogReferenceBoardTiles / Mathf.Max(1, Mathf.Max(width, height)), FogScaleMin, 1f);
    }
}
