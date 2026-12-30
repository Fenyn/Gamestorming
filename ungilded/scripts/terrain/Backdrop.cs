using Ungilded.Data;
using System.Linq;
using Godot;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// Dresses the space around the battle map for one biome: builds the far scenery that is not
/// terrain (the ground surround, drifting motes) as its own children. Sky, fog and light belong to
/// the biome's <see cref="Ungilded.Look.LookScene"/>. The ground outside the board is no longer scenery at all — it is the
/// generated halo of <see cref="SkirtLayout"/>, rendered by the ordinary terrain mesh builder — so
/// what is left here is the matte surround the halo rim dissolves into, plus the HD-2D sprite
/// scatter <see cref="TileDecor"/> spreads over board AND halo alike.
///
/// Structure only — every colour and tunable comes from <see cref="BackdropThemes"/>; the constants
/// here are placement geometry shared by all themes. Built in code with the same flat-colour material
/// language as <see cref="MapMaterials"/>. <see cref="Apply"/> is idempotent:
/// it clears its own scenery first, so restarting an encounter never stacks backdrops.
/// </summary>
[Tool]
public partial class Backdrop : Node3D
{
    // ── Placement geometry (theme-independent structure) ──

    /// <summary>Side length of the matte ground surround. Its own far edge has to sit deep enough
    /// inside the fog to be invisible, or it draws a hard horizon line across the sky — which is why
    /// this is much larger than the old apron-backed plane needed to be.</summary>
    private const float GroundPlaneSize = 2400f;

    /// <summary>
    /// Ground surround Y. A hair below the halo's outer ring (flat at elevation 0), so the two read
    /// as one surface running into the fog and the rim's own void cliff is buried. The surround is a
    /// FRAME rather than a plane for exactly this reason: a solid plane this high would also roof
    /// over a canyon carved inside the board.
    /// </summary>
    private const float GroundPlaneY = -0.05f;

    // ── Motes: deliberately sparse, small, and faint — ambience in motion, never readable as
    //    stray white squares in a still frame. ──
    private const float MoteLifetimeSeconds = 12f;
    private const float MoteQuadSize = 0.055f;
    private const float MoteFieldHalfHeight = 2.2f;
    private const float MoteFieldCenterY = 2.0f;
    private const float MoteFieldPadding = 2f;
    private const float MoteSpeedMin = 0.05f;
    private const float MoteSpeedMax = 0.25f;
    private const string MotesName = "Motes";

    // In a room the motes drift slowly enough to stay between the walls for as long as they live.
    private const float RoomMoteSpeedMin = 0.015f;
    private const float RoomMoteSpeedMax = 0.05f;
    private const float RoomMotesPerSquareMetre = 0.5f;

    private BackdropThemeDefinition? _theme;

    /// <summary>The scenery of the authored room on the board, or null.</summary>
    public RoomScenery? Scenery { get; private set; }

    /// <summary>The secret doors of the board that nobody has opened.</summary>
    public System.Collections.Generic.List<SecretDoorway> Secrets { get; } = new();

    /// <summary>
    /// Apply <paramref name="biomeId"/>'s backdrop (null/unknown → the neutral default) around a
    /// board of the given tile bounds. Rebuilds this node's scenery children.
    ///
    /// <paramref name="skirt"/> is the rendered board-plus-halo layout and
    /// <paramref name="skirtHeights"/> its heights, both in SKIRT tile coordinates; the tile decor
    /// runs over all of it. A flat board passes null and <see cref="TerrainHeightMap.Flat"/>, which
    /// scatters decor over the placeholder board only.
    /// </summary>
    public void Apply(
        string? biomeId,
        SkirtResult? skirt,
        TerrainHeightMap skirtHeights,
        int gridWidth,
        int gridHeight,
        Shader? outskirtsMistShader = null,
        System.Func<int, float>? haloShade = null,
        bool bareRoads = false,
        System.Collections.Generic.IReadOnlySet<Vector2I>? bare = null,
        System.Collections.Generic.IReadOnlyCollection<string>? usedFinds = null,
        TerrainCutaway? cutaway = null)
    {
        var theme = BackdropThemes.Get(biomeId);
        _theme = theme;

        this.ClearChildren();
        Vector3 center = GridSpace.BoardCenter(gridWidth, gridHeight);
        int margin = skirt?.Margin ?? 0;
        if (theme.HasGroundPlane && skirt?.OpenLand != true)
            AddGroundSurround(center, gridWidth, gridHeight, margin, theme);

        var decorLayout = skirt?.Layout;
        var dressing = RoomDressing.For(decorLayout?.RoomId);
        Scenery = dressing == null ? null : RoomScenery.Build(dressing, decorLayout!, skirtHeights, margin, usedFinds ?? System.Array.Empty<string>(), cutaway);
        if (Scenery != null) AddChild(Scenery);
        var own = dressing?.Own.Select(square => RoomDressing.Turned(square, decorLayout!.Mirrored, gridHeight)).ToHashSet();
        if (dressing != null) bare = dressing.Bare.Select(square => RoomDressing.Turned(square, decorLayout!.Mirrored, gridHeight)).Concat(bare ?? Enumerable.Empty<Vector2I>()).ToHashSet();
        var decor = TileDecor.Build(
            theme, decorLayout,
            decorLayout?.Width ?? gridWidth, decorLayout?.Height ?? gridHeight,
            skirtHeights, margin, haloShade, bareRoads, bare, bones: dressing?.Tidy != true);
        if (decor != null) AddChild(decor);
        if (FeatureProps.Build(theme, decorLayout, skirtHeights, margin, own) is { } props) AddChild(props);
        Secrets.Clear();
        Secrets.AddRange(SecretDoorway.Build(theme, decorLayout, skirtHeights, margin, cutaway));
        foreach (var secret in Secrets) AddChild(secret);
        if (theme.WallsAreTrees && ClosedExits.Build(theme.BiomeId, decorLayout, skirtHeights, margin) is { } closed) AddChild(closed);
        if (decorLayout != null && RoomBackdrops.HasRopes(decorLayout.RoomId)) AddChild(RopeRails.Build(decorLayout, skirtHeights, margin));
        if (decorLayout != null && RoomBackdrops.HasFalls(decorLayout.RoomId)) AddChild(WaterFalls.Build(decorLayout, skirtHeights, margin));
        if (decorLayout != null && RoomBackdrops.HasLogBridge(decorLayout.RoomId)) AddChild(LogBridge.Build(decorLayout, skirtHeights, margin));
        if (decorLayout != null && RoomBackdrops.LightsFor(decorLayout.RoomId) is { } lights)
            AddChild(RoomLights.Build(decorLayout, skirtHeights, margin, lights.Shafts, lights.Fungus));
        if (decorLayout?.Snowfall == true) AddChild(Snowfall.Build(center, gridWidth, gridHeight));

        if (theme.Particles == BackdropParticleKind.Motes)
            AddMotes(center with { Y = MoteFieldCenterY },
                new Vector3(gridWidth * 0.5f + MoteFieldPadding, MoteFieldHalfHeight, gridHeight * 0.5f + MoteFieldPadding),
                theme.MoteCount, MoteSpeedMin, MoteSpeedMax, theme);
        if (outskirtsMistShader != null && theme.OutskirtsMistOpacity > 0 && margin > 4)
            AddChild(OutskirtsMist.Build(outskirtsMistShader, gridWidth, gridHeight, margin, theme));
    }

    // ---------------------------------------------------------------- Scenery

    /// <summary>
    /// The matte ground the halo's outer ring runs out onto: four quads forming a frame around the
    /// rendered terrain's footprint, out to the fog horizon. The hole is what makes it a frame and
    /// not a plane — see <see cref="GroundPlaneY"/>.
    /// </summary>
    private void AddGroundSurround(
        Vector3 boardCenter, int gridWidth, int gridHeight, int margin, BackdropThemeDefinition theme)
    {
        float x0 = -margin, z0 = -margin;
        float x1 = gridWidth + margin, z1 = gridHeight + margin;
        float ox0 = boardCenter.X - GroundPlaneSize * 0.5f, oz0 = boardCenter.Z - GroundPlaneSize * 0.5f;
        float ox1 = boardCenter.X + GroundPlaneSize * 0.5f, oz1 = boardCenter.Z + GroundPlaneSize * 0.5f;

        var buffer = new MeshBuffer(withUv: false, withColor: false);
        AddSurroundQuad(buffer, ox0, oz0, ox1, z0);   // south of the terrain
        AddSurroundQuad(buffer, ox0, z1, ox1, oz1);   // north
        AddSurroundQuad(buffer, ox0, z0, x0, z1);     // west
        AddSurroundQuad(buffer, x1, z0, ox1, z1);     // east

        AddChild(new MeshInstance3D
        {
            Name = "GroundSurround",
            Mesh = buffer.ToArrayMesh(
                "backdrop_ground", MapMaterials.Build(theme.GroundPlaneColor, "backdrop_ground")),
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        });
    }

    /// <summary>One up-facing quad of the surround, spanning x0..x1 by z0..z1 at the surround's Y.</summary>
    private static void AddSurroundQuad(MeshBuffer buffer, float x0, float z0, float x1, float z1) =>
        TerrainGeometry.AddQuad(buffer, null,
            new Vector3(x0, GroundPlaneY, z0), new Vector3(x1, GroundPlaneY, z0),
            new Vector3(x1, GroundPlaneY, z1), new Vector3(x0, GroundPlaneY, z1));

    /// <summary>Put the motes of this backdrop inside <paramref name="room"/> (world metres) instead of all over the board.</summary>
    public void KeepMotesIn(Aabb room)
    {
        if (_theme is not { Particles: BackdropParticleKind.Motes } theme) return;
        if (GetNodeOrNull(MotesName) is { } old)
        {
            RemoveChild(old);
            old.QueueFree();
        }
        float drift = RoomMoteSpeedMax * MoteLifetimeSeconds + MoteQuadSize;
        var half = (room.Size * 0.5f - Vector3.One * drift).Max(Vector3.Zero);
        int count = Mathf.Max(1, Mathf.RoundToInt(room.Size.X * room.Size.Z * RoomMotesPerSquareMetre));
        AddMotes(ToLocal(room.GetCenter()), half, count, RoomMoteSpeedMin, RoomMoteSpeedMax, theme);
    }

    /// <summary>
    /// Slow ambient motes drifting over the whole board. Preprocessed for a full lifetime so the
    /// field is already populated on the first rendered frame.
    /// </summary>
    private void AddMotes(Vector3 center, Vector3 halfExtents, int count, float slowest, float fastest, BackdropThemeDefinition theme)
    {
        using var skin = new StandardMaterial3D
        {
            ResourceName = "backdrop_mote",
            AlbedoColor = MapMaterials.ToGodot(theme.MoteColor),
            ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded,
            Transparency = BaseMaterial3D.TransparencyEnum.Alpha,
            BillboardMode = BaseMaterial3D.BillboardModeEnum.Enabled,
        };
        bool lifts = theme.MoteGain > 1f;
        if (lifts)
        {
            // The ground's own light times the gain.
            skin.BlendMode = BaseMaterial3D.BlendModeEnum.Mul;
            skin.AlbedoColor = Colors.White;
            skin.VertexColorUseAsAlbedo = true;
            skin.DisableFog = true;
        }
        Color none = lifts ? Colors.White : Colors.Transparent, most = lifts ? Colors.White * theme.MoteGain : Colors.White;
        using var quad = new QuadMesh
        {
            Size = new Vector2(MoteQuadSize, MoteQuadSize),
            Material = skin,
        };

        // Disposed here for the reason given in ChannelMist.
        using var process = new ParticleProcessMaterial
        {
            EmissionShape = ParticleProcessMaterial.EmissionShapeEnum.Box,
            EmissionBoxExtents = halfExtents,
            Gravity = Vector3.Zero,
            Direction = Vector3.Up,
            Spread = 180f,
            InitialVelocityMin = slowest,
            InitialVelocityMax = fastest,
            ColorRamp = new GradientTexture1D
            {
                UseHdr = true,
                Gradient = new Gradient
                {
                    Offsets = new[] { 0f, 0.25f, 0.75f, 1f },
                    Colors = new[] { none, most, most, none },
                },
            },
        };

        AddChild(new GpuParticles3D
        {
            Name = MotesName,
            Amount = count,
            Lifetime = MoteLifetimeSeconds,
            Preprocess = MoteLifetimeSeconds,
            DrawPass1 = quad,
            Position = center,
            // Explicit AABB: the default is far smaller than the emission box, and an undersized one
            // culls the whole system the moment the camera orbits off-centre.
            VisibilityAabb = new Aabb(-halfExtents, halfExtents * 2f).Grow(fastest * MoteLifetimeSeconds),
            ProcessMaterial = process,
        });
    }
}
