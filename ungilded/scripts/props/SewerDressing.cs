using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Look;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Props;

/// <summary>
/// Sewer props for one board. Each prop has an architectural reason and a rule that places it:
/// torches beside passage mouths and along long unbroken walls, drain grates where water drains,
/// puddles where water comes from, slime beside the sludge, bones gathered in corners and niches,
/// rubble fallen against walls (<see cref="Placed"/> lists each with its rule). Also the drain pipes
/// pouring into the sludge and onto the floor, the Encounter 4 sigil on the far wall behind its
/// anchor, the marks an authored halo asks for (outfall pipes, a skeleton), arches and outflow over
/// the culverts, stone kerbs along the channels and drips over the puddles. Ties between equal
/// candidates hash off the layout seed, so a board always dresses the same way. Floor props stay
/// off spawn anchors (<see cref="BoardAnchors"/>); the board itself only gets flat decals, so
/// nothing stands on a tile a unit may take.
///
/// Wall props hang on any full-height wall face that looks onto the board or the halo floor near
/// it. While the camera cuts a wall down (<see cref="TerrainCutaway"/>), the props on it hide.
/// The placed sigil and the tiles under wet decals stay readable for cutscene staging.
/// </summary>
[Tool]
public partial class SewerDressing : LookDressing
{
    [Export] public PackedScene? TorchScene { get; set; }
    [Export] public PackedScene? SludgePipeScene { get; set; }
    [Export] public PackedScene? WaterPipeScene { get; set; }
    [Export] public PackedScene? SigilScene { get; set; }
    [Export] public PackedScene? DripsScene { get; set; }

    /// <summary>Puddle laid at the foot of each water pipe.</summary>
    [Export] public DecorSprite? PipePuddle { get; set; }

    /// <summary>Skeleton slumped against a wall at a "skeleton" mark; its size is its width.</summary>
    [Export] public DecorSprite? SlumpedSkeleton { get; set; }

    /// <summary>Degrees from upright the skeleton leans back against its wall.</summary>
    [Export(PropertyHint.Range, "0,80,1")] public float SkeletonLean { get; set; } = 30f;

    /// <summary>Floor tiles this many rings around a skeleton mark get no clutter.</summary>
    [Export] public int SkeletonClearance { get; set; } = 1;

    /// <summary>Wall faces looking onto floor this many rings out still carry props.</summary>
    [Export] public int FaceRings { get; set; } = 2;

    /// <summary>A face must rise this far above its floor to carry props, metres. Keeps them off
    /// the low pillars.</summary>
    [Export] public float MinFaceHeight { get; set; } = 1.5f;

    /// <summary>Walls shorter than this many tiles get no water pipe.</summary>
    [Export] public int WaterPipeMinWall { get; set; } = 8;

    /// <summary>Anchor whose far wall carries the sigil; boards without it get none.</summary>
    [Export] public string SigilAnchor { get; set; } = "";

    /// <summary>Sigil centre height above the floor, metres.</summary>
    [Export] public float SigilHeight { get; set; } = 0.78f;

    /// <summary>Gap between a wall prop and its wall, metres, so it never z-fights the bricks.</summary>
    [Export] public float WallInset { get; set; } = 0.03f;

    /// <summary>Height the drips fall from, metres above the floor.</summary>
    [Export] public float DripHeight { get; set; } = 4f;

    /// <summary>Wall props, grates and the sigil keep this far apart, metres.</summary>
    [Export] public float WallPropGap { get; set; } = 1.5f;

    /// <summary>Slime stain down the wall behind every pipe; its size is its width.</summary>
    [Export] public DecorSprite? PipeStain { get; set; }

    /// <summary>Mist rising off the channels and the sludge on the board, and its colour over each.</summary>
    [Export] public PackedScene? ChannelMistScene { get; set; }
    [Export] public Color WaterMistColor { get; set; } = new(0.55f, 0.66f, 0.6f, 0.09f);
    [Export] public Color SludgeMistColor { get; set; } = new(0.42f, 0.4f, 0.22f, 0.05f);

    /// <summary>Culvert arch: spring and crown height above the run, metres, and halo rings roofed.</summary>
    [Export] public float ArchSpring { get; set; } = 0.8f;
    [Export] public float ArchCrown { get; set; } = 1.5f;
    [Export] public int ArchDepth { get; set; } = 2;
    [Export] public int ArchSegmentsPerTile { get; set; } = 8;

    /// <summary>Streaks drifting out of each culvert mouth, and their colour over water and sludge.</summary>
    [Export] public PackedScene? FlowScene { get; set; }
    [Export] public Color WaterFlowColor { get; set; } = new(0.5f, 0.62f, 0.6f, 0.35f);
    [Export] public Color SludgeFlowColor { get; set; } = new(0.34f, 0.36f, 0.18f, 0.45f);

    /// <summary>Streaks ride this far above the run's surface, metres.</summary>
    [Export] public float FlowLift { get; set; } = 0.015f;

    /// <summary>Channel kerb width and height, metres, its brightness against the wall tint, and
    /// how many halo rings out it runs.</summary>
    [Export] public float KerbWidth { get; set; } = 0.12f;
    [Export] public float KerbHeight { get; set; } = 0.07f;
    [Export] public float KerbShade { get; set; } = 1.25f;
    [Export] public int KerbRings { get; set; } = 4;

    /// <summary>An opening that runs at least this many tiles off the board is a passage; a
    /// shallower one is a niche, a bay or an apse.</summary>
    [Export] public int PassageDepth { get; set; } = 3;

    /// <summary>decor_sprite.gdshader: decals, wall sprites and bones take the look's halo per pixel,
    /// so they dim with the floor when the lit rect moves. Null bakes the halo shade in at dress time.</summary>
    [Export] public Shader? DecorShader { get; set; }

    /// <summary>decor_sprite_blend.gdshader: the same for a decor sprite whose tint is see-through.</summary>
    [Export] public Shader? DecorBlendShader { get; set; }

    /// <summary>prop_mesh.gdshader: the same for the meshes of a prop model (chest, ladder).</summary>
    [Export] public Shader? DecorMeshShader { get; set; }

    private const int SaltPipe = 0x51A5;

    private DecorPainter? _painter;
    private Node3D? _props;
    private readonly DressLedger _ledger = new();
    private readonly HashSet<Vector2I> _wet = new();
    private readonly List<Node3D> _torches = new();

    /// <summary>The state one <see cref="Dress"/> call shares between its rules.</summary>
    private sealed record Pass(DressingContext Context, List<WallFace> Faces, WallProps Props, List<Vector3> Taken,
        HashSet<PF2eVec> Reserved, Func<float, float> Shade)
    {
        /// <summary>Tiles only a detail with <see cref="RoomDetail.LeavesPipes"/> keeps: the drain pipes count them as open.</summary>
        public HashSet<PF2eVec> UnderPipes { get; } = new();
        public int Margin => Context.Skirt.Margin;
        public MapLayout Layout => Context.Skirt.Layout;
        public Vector2I Board(Vector2I skirt) => skirt - new Vector2I(Margin, Margin);
        public Vector2I Board(PF2eVec skirt) => new(skirt.x - Margin, skirt.y - Margin);
        public int Ring(Vector2I skirt) => SewerSites.Ring(Context.Skirt, skirt);
        public float FloorShade(Vector2I skirt) => Shade(Mathf.Max(0f, Ring(skirt) - 0.5f));
        public float FloorY(Vector2I skirt) => Context.SkirtHeights.CenterY(new PF2eVec(skirt.X, skirt.Y));
    }

    /// <summary>The sigil placed for this board, or null.</summary>
    public SewerSigil? Sigil { get; private set; }

    /// <summary>The slumped skeleton placed for this board, or null.</summary>
    public Sprite3D? Skeleton { get; private set; }

    /// <summary>Board tiles (halo included) under a wet decal: a puddle or slime.</summary>
    public IReadOnlyCollection<Vector2I> WetTiles => _wet;

    /// <summary>The wall torches placed for this board.</summary>
    public IReadOnlyList<Node3D> Torches => _torches;

    /// <summary>Every torch, grate and floor decal placed for this board, with the rule that placed it.</summary>
    public IReadOnlyList<DressPlacement> Placed => _ledger.Placed;

    /// <summary>The openings in this board's outline, in skirt coordinates.</summary>
    public IReadOnlyList<SewerOpening> Openings { get; private set; } = Array.Empty<SewerOpening>();

    /// <summary>The chamber walls torches may hang on, in skirt coordinates.</summary>
    public IReadOnlyList<WallRun> WallRuns { get; private set; } = Array.Empty<WallRun>();

    public override void Clear()
    {
        Sigil = null;
        Skeleton = null;
        _bodyItems.Clear();
        _glints.Clear();
        _wet.Clear();
        _torches.Clear();
        _lights.Clear();
        foreach (var rule in _ruleOnly) rule.Free();
        _ruleOnly.Clear();
        _torchLights.Clear();
        _torchNotes.Clear();
        _ledger.Clear();
        _interactables.Clear();
        InteractablesGiven = 0;
        Openings = Array.Empty<SewerOpening>();
        WallRuns = Array.Empty<WallRun>();
        if (_props == null) return;
        RemoveChild(_props);
        _props.QueueFree();
        _props = null;
    }

    public override void Dress(DressingContext context, Func<float, float> haloShade) =>
        new StagedWork(DressSteps(context, haloShade)).Finish();

    public override IEnumerable<Func<bool>?> DressSteps(DressingContext context, Func<float, float> haloShade)
    {
        Clear();
        var skirt = context.Skirt;
        int margin = skirt.Margin;

        _props = new Node3D { Name = "SewerProps" };
        AddChild(_props);

        var anchors = BoardAnchors.For(context.Board);
        var reserved = new HashSet<PF2eVec>(anchors.Values.Select(a => new PF2eVec(a.x + margin, a.y + margin)));
        foreach (var mark in skirt.Plan?.Marks.Where(m => m.Kind == SewerBoard.SkeletonMark) ?? Enumerable.Empty<HaloMark>())
            for (int dy = -SkeletonClearance; dy <= SkeletonClearance; dy++)
                for (int dx = -SkeletonClearance; dx <= SkeletonClearance; dx++)
                    reserved.Add(new PF2eVec(mark.X + margin + dx, mark.Y + margin + dy));
        var faces = WallFaces.Chamber(skirt, context.SkirtHeights, FaceRings, MinFaceHeight);
        if (faces.Count == 0) yield break;
        _painter ??= new DecorPainter(DecorShader, DecorBlendShader, DecorMeshShader);
        var pass = new Pass(context, faces, new WallProps(_props, context.Cutaway, WallInset, _painter), new List<Vector3>(), reserved, haloShade);
        KeepOffPieces(pass);
        var culverts = CulvertSpans.Find(context).ToList();
        Openings = SewerSites.Openings(skirt, PassageDepth);
        yield return null;
        WallRuns = SewerWalls.Runs(faces.Where(f => f.OpenRing <= TorchRings));

        var sigil = PlaceSigil(pass, anchors);
        PlaceAuthoredTorches(pass, sigil);
        yield return null;
        Skeleton = SewerMarks.Place(pass.Props, _props, context, faces,
            new SewerMarkArt(WaterPipeScene, PipePuddle, WallGrate, SlumpedSkeleton, FloorGrate, PipeStain, SkeletonLean),
            pass.Taken, haloShade, _ledger);
        yield return null;
        foreach (var step in PlaceClimbs(pass)) yield return step;
        PlaceAuthoredProps(pass);
        yield return null;
        PlaceDetails(pass);
        yield return null;
        CulvertArches.Place(_props, context, new ArchShape(ArchSpring, ArchCrown, ArchDepth, ArchSegmentsPerTile));
        yield return null;
        if (FlowScene != null) CulvertFlows.Place(_props, context, FlowScene, WaterFlowColor, SludgeFlowColor, FlowLift);
        if (ChannelMistScene != null) ChannelMist.Place(_props, context, ChannelMistScene, WaterMistColor, SludgeMistColor);
        yield return null;
        ChannelKerbs.Place(_props, context, MapMaterials.StoneTrim(MapThemes.Sewer, "channel_kerb", KerbShade, always: true),
            new KerbShape(KerbWidth, KerbHeight), KerbRings);
        yield return null;
        foreach (var step in PlacePipes(pass)) yield return step;
        foreach (var step in PlaceChannels(pass)) yield return step;
        PlaceGrates(pass);
        yield return null;
        PlaceTorches(pass, sigil);
        yield return null;
        PlaceChannelEndGrates(pass);
        yield return null;
        PlaceFloor(pass, culverts);
        yield return null;
        foreach (var p in _ledger.OfKind(DressKind.Puddle, DressKind.Slime)) _wet.Add(p.Tile);
        PlaceDrips(pass);
    }

    // ─────────────────────────── wall props ───────────────────────────

    private WallFace? PlaceSigil(Pass pass, IReadOnlyDictionary<string, PF2eVec> anchors)
    {
        if (SigilScene == null || SigilAnchor.Length == 0 || !anchors.TryGetValue(SigilAnchor, out var anchor)) return null;
        int margin = pass.Margin;
        int row = anchor.y + margin;
        // The far wall is the low-x side, where the party faces its enemies.
        var face = pass.Faces.Where(f => f.Normal == new Vector2I(1, 0) && f.Open.y == row && f.Wall.x < anchor.x + margin)
            .OrderByDescending(f => f.Wall.x).FirstOrDefault();
        if (face == default) return null;
        var at = face.Foot(margin) + Vector3.Up * SigilHeight + WallProps.Out(face) * WallInset;
        Sigil = pass.Props.AddScene(SigilScene, face, at, pass.Shade(face.OpenRing)) as SewerSigil;
        pass.Taken.Add(at);
        return face;
    }
}
