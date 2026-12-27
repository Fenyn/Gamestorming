using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Data;
using Ungilded.Look;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Props;

/// <summary>A prop that marks something the party can use: the board tile it stands for, what it
/// is ("ladder", "stairs", "chest" and so on) and the node holding its sprites and lights.</summary>
public readonly record struct PlacedInteractable(Vector2I Tile, string What, Node3D Node);

/// <summary>Props for the things on a field the party can use, so none is only a key prompt.
/// A climb gets a ladder on its wall, or ladder rails standing out of a hole when it has no wall,
/// and stone steps in its wall (the nearest one when it has none) only where the exit says stairs.
/// A climb down also gets a hole in the floor, a climb up a shaft of light. An
/// authored prop line gets its own sprite or scene: a chest on its tile, the slumped skeleton, the
/// sigil, a sluice lever, a floor grate. Each sits on its tile or the named wall face, takes the
/// room's shade and is kept clear of floor clutter.</summary>
public partial class SewerDressing
{
    /// <summary>Low-poly prop models (assets/models/props): a ladder whose origin sits on the wall
    /// plane with its feet out along +Z, the ladder's top for a floor hatch, and a chest whose front
    /// faces −Z, origin at the bottom centre. When one is missing its sprite below stands in.</summary>
    [Export] public PackedScene? LadderModel { get; set; }
    [Export] public PackedScene? LadderTopModel { get; set; }

    /// <summary>A length of upright ladder that stacks, for a face taller than <see cref="LadderModel"/>
    /// reaches, and its height in metres.</summary>
    [Export] public PackedScene? LadderShaftModel { get; set; }
    [Export] public float LadderShaftMetres { get; set; } = 0.6f;
    [Export] public float LadderReach { get; set; } = 2.5f;
    [Export] public PackedScene? ChestModel { get; set; }

    /// <summary>Wall prop models with their origin on the wall face, bottom centre, front toward
    /// −Z: the sluice lever (and its height above the floor, metres) and the stair mouth facing.</summary>
    [Export] public PackedScene? SluiceLeverModel { get; set; }
    [Export] public float SluiceLeverLift { get; set; } = 0.5f;

    /// <summary>Size of the lever against its model, so it reads from the field camera.</summary>
    [Export] public float SluiceLeverScale { get; set; } = 1.8f;
    [Export] public PackedScene? StairMouthModel { get; set; }

    /// <summary>arch_opening.gdshader and the stair mouth's opening: width and top (metres), the
    /// springing line of its round head, and the dark it shows.</summary>
    [Export] public Shader? ArchOpeningShader { get; set; }
    [Export] public Vector2 ArchOpeningSize { get; set; } = new(0.8f, 1.7f);
    [Export] public float ArchOpeningSpring { get; set; } = 1.3f;
    [Export] public Color ArchOpeningColor { get; set; } = new(0.06f, 0.05f, 0.04f);

    [Export] public DecorSprite? Ladder { get; set; }

    /// <summary>Ladder rails standing up out of a floor hatch, for a climb down with no wall.</summary>
    [Export] public DecorSprite? LadderTop { get; set; }
    [Export] public DecorSprite? StairMouth { get; set; }

    /// <summary>Warm light just inside a stair mouth, so its steps show: colour, energy, range, and
    /// its place (metres out from the wall, metres up).</summary>
    [Export] public Color StairLightColor { get; set; } = new(1f, 0.7f, 0.45f);
    [Export] public float StairLightEnergy { get; set; } = 0.6f;
    [Export] public float StairLightRange { get; set; } = 2f;
    [Export] public Vector2 StairLightOffset { get; set; } = new(0.3f, 0.6f);
    [Export] public DecorSprite? ClimbHole { get; set; }
    [Export] public DecorSprite? Chest { get; set; }
    [Export] public DecorSprite? SluiceLever { get; set; }

    /// <summary>Spot light falling down over a climb that leads up, and its height above the floor.</summary>
    [Export] public PackedScene? ClimbShaftScene { get; set; }
    [Export] public float ClimbShaftHeight { get; set; } = 3.5f;

    /// <summary>The way down from the street: a stairwell dug into the stone. Origin on the wall face at the
    /// floor, +Z out of the wall, the flight climbs along +X one tile in (FieldSites.StreetClimbs).</summary>
    [Export] public PackedScene? StreetStepsScene { get; set; }

    /// <summary>The marker in <see cref="StreetStepsScene"/> the key cue floats over.</summary>
    public const string CueMarker = "Cue";

    private readonly List<PlacedInteractable> _interactables = new();

    /// <summary>Every climb and authored prop the last <see cref="Dress"/> marked. A node with no
    /// children is a site whose art or wall was missing.</summary>
    public IReadOnlyList<PlacedInteractable> Interactables => _interactables;

    /// <summary>Climbs and authored props the last <see cref="Dress"/> was given.</summary>
    public int InteractablesGiven { get; private set; }

    private IEnumerable<Func<bool>?> PlaceClimbs(Pass pass)
    {
        InteractablesGiven = (pass.Context.Climbs?.Count ?? 0) + (pass.Context.Props?.Count(p => p.Kind != PropKind.Detail) ?? 0);
        foreach (var climb in pass.Context.Climbs ?? System.Array.Empty<ClimbSite>())
        {
            var face = climb.WallSide == ClimbSite.NoWall ? null : FaceBeside(pass, climb.Tile, climb.ToWall);
            bool down = climb.Kind == ClimbKind.Down;
            // Stone steps only where the exit says stairs; otherwise a ladder on its wall, or rails
            // standing out of the hole when there is no wall.
            string what = climb.Stairs ? "stairs" : face != null ? "ladder" : "hatch";
            var holder = Holder(pass, climb.Tile, what);
            var props = new WallProps(holder, pass.Context.Cutaway, WallInset, _painter);
            var centre = TileCentre(pass, climb.Tile);
            if (climb.Kind == ClimbKind.Street && face is { } street && StreetStepsScene?.Instantiate() is Node3D way)
            {
                PlaceStairwell(pass, holder, street, way);
            }
            else if (what == "ladder" && face is { } shaft && shaft.TopY - shaft.FloorY > LadderReach && LadderShaftModel != null)
                for (float y = 0f; y + LadderShaftMetres <= shaft.TopY - shaft.FloorY; y += LadderShaftMetres)
                    AddModel(holder, LadderShaftModel, new Transform3D(shaft.Facing, shaft.Foot(pass.Margin) + Vector3.Up * y));
            else if (what == "ladder" && face is { } ladderWall && LadderModel != null)
                // The model's origin is on the wall plane and its feet stand out along +Z: the
                // face's basis turns +Z out of the wall, so the lean points away from it.
                AddModel(holder, LadderModel, new Transform3D(ladderWall.Facing, ladderWall.Foot(pass.Margin)));
            else if (what == "ladder" && face is { } spriteWall && Ladder != null)
                props.AddSprite("Ladder", Ladder, spriteWall, pass.Margin, 0f, 0f, pass.Shade(spriteWall.OpenRing), onWall: false);
            else if (what == "hatch" && LadderTopModel != null)
                AddModel(holder, LadderTopModel, new Transform3D(new Basis(Vector3.Up, Mathf.DegToRad(climb.Yaw)), centre));
            else if (what == "hatch" && LadderTop != null)
                FloorClutter.AddStanding(holder, LadderTop, centre, false, pass.FloorShade(Skirt(pass, climb.Tile)), _painter);
            else if (what == "stairs" && (StairMouthModel != null || StairMouth != null) && (face ?? NearestFace(pass, climb.Tile)) is { } stairWall)
            {
                if (StairMouthModel != null)
                {
                    // The wall mesh is solid behind the facing: the model's passage is dropped and
                    // a dark arch-cut quad stands flush in the opening instead.
                    AddModel(holder, StairMouthModel, OnWall(stairWall, pass.Margin, 0f), clipBehindWall: true);
                    AddArchOpening(holder, stairWall, pass.Margin);
                }
                else props.AddSprite("StairMouth", StairMouth!, stairWall, pass.Margin, 0f, 0f, pass.Shade(stairWall.OpenRing), onWall: false);
                holder.AddChild(new OmniLight3D
                {
                    Name = "StairLight",
                    Position = stairWall.Foot(pass.Margin) + WallProps.Out(stairWall) * StairLightOffset.X + Vector3.Up * StairLightOffset.Y,
                    LightColor = StairLightColor,
                    LightEnergy = StairLightEnergy,
                    OmniRange = StairLightRange,
                });
            }
            yield return null;
            if ((down || what == "hatch") && ClimbHole != null)
                FloorClutter.AddDecal(holder, ClimbHole, centre, 0, pass.FloorShade(Skirt(pass, climb.Tile)), _painter);
            yield return null;
            if (climb.Kind == ClimbKind.Up && ClimbShaftScene?.Instantiate() is Node3D light)
            {
                light.Position = TileCentre(pass, climb.Tile) + Vector3.Up * ClimbShaftHeight;
                holder.AddChild(light);
            }
            yield return null;
        }
    }

    /// <summary>The rock round the stairwell by tiles along the flight and into the wall: metres above the floor, or
    /// <see cref="TerrainCutaway.FullHeight"/>. The passage and flight are dug to the floor, a low rim keeps the
    /// alcove side open to view, and the doorway stands in the wall that runs on to the drain's far side.</summary>
    private static readonly (int Along, int Into, float Height)[] StairwellRock =
    {
        (0, 0, 0f), (0, 1, 0f), (1, 1, 0f), (2, 1, 0f), (1, 0, 0.5f), (2, 0, TerrainCutaway.FullHeight),
        (3, 1, TerrainCutaway.FullHeight), (4, 1, TerrainCutaway.FullHeight), (5, 1, TerrainCutaway.FullHeight),
        (6, 1, TerrainCutaway.FullHeight), (7, 1, TerrainCutaway.FullHeight), (0, 2, TerrainCutaway.FullHeight),
        (1, 2, TerrainCutaway.FullHeight), (2, 2, TerrainCutaway.FullHeight), (3, 2, TerrainCutaway.FullHeight),
        (4, 2, TerrainCutaway.FullHeight), (5, 2, TerrainCutaway.FullHeight), (6, 2, TerrainCutaway.FullHeight),
        (7, 2, TerrainCutaway.FullHeight),
    };

    private static void AddRockTop(Node3D way, Vector3 at, Vector2 size) => way.AddChild(new MeshInstance3D
    {
        Mesh = new PlaneMesh { Size = size },
        MaterialOverride = MapMaterials.StoneTrim(MapThemes.Sewer, "stairwell_top", BackdropThemes.Get(MapThemes.Sewer.BiomeId).CutawayCapShade, always: true),
        Position = at,
    });

    private void PlaceStairwell(Pass pass, Node3D holder, WallFace wall, Node3D way)
    {
        way.Transform = new Transform3D(wall.Facing, wall.Foot(pass.Margin));
        holder.AddChild(way);
        _painter?.PaintModel(way);
        float top = wall.TopY - wall.FloorY;
        // The doorway's roof and the top of the far wall: the same stone as the wall tops beside them.
        AddRockTop(way, new Vector3(2f, top, -1.5f), Vector2.One);
        AddRockTop(way, new Vector3(1f, top, -2.5f), new Vector2(3f, 1f));
        // The terrain ends on the flight's far side: its wall, in the drain's own brick.
        var brick = new MeshBuffer();
        TerrainGeometry.AddWallQuad(brick, null, new Vector3(-0.5f, top, -2f), new Vector3(2.5f, top, -2f),
            new Vector3(2.5f, 0f, -2f), new Vector3(-0.5f, 0f, -2f));
        // The end of that wall, over the passage's foot.
        TerrainGeometry.AddWallQuad(brick, null, new Vector3(-0.5f, top, -3f), new Vector3(-0.5f, top, -2f),
            new Vector3(-0.5f, 0f, -2f), new Vector3(-0.5f, 0f, -3f));
        way.AddChild(new MeshInstance3D { Name = "FarWall", Mesh = brick.ToArrayMesh("stairwell_wall", MapMaterials.Wall(MapThemes.Sewer, SurfaceType.Stone)) });
        var along = new Vector2I(Mathf.RoundToInt(wall.Facing.X.X), Mathf.RoundToInt(wall.Facing.X.Z));
        var into = new Vector2I(-wall.Normal.X, -wall.Normal.Y);
        pass.Context.Cutaway?.Dig(way, StairwellRock.ToDictionary(
            r => (wall.Wall.x + along.X * r.Along + into.X * r.Into, wall.Wall.y + along.Y * r.Along + into.Y * r.Into),
            r => r.Height < TerrainCutaway.FullHeight ? wall.FloorY + r.Height : r.Height), into);
    }

    private void PlaceAuthoredProps(Pass pass)
    {
        foreach (var prop in pass.Context.Props ?? System.Array.Empty<PropSite>())
        {
            if (prop.Kind == PropKind.Detail) continue;
            var holder = Holder(pass, prop.Tile, prop.Kind.ToString().ToLowerInvariant());
            var props = new WallProps(holder, pass.Context.Cutaway, WallInset, _painter);
            var face = prop.Side == ClimbSite.NoWall ? null : FaceBeside(pass, prop.Tile, prop.ToWall);
            var centre = TileCentre(pass, prop.Tile);
            float floorShade = pass.FloorShade(Skirt(pass, prop.Tile));
            switch (prop.Kind)
            {
                case PropKind.Chest when ChestModel != null || Chest != null:
                    var spot = centre + new Vector3(prop.ToWall.X, 0f, prop.ToWall.Y) * WallLean;
                    if (ChestModel != null) AddModel(holder, ChestModel, new Transform3D(ChestFacing(prop), spot));
                    else FloorClutter.AddStanding(holder, Chest!, spot, false, floorShade, _painter);
                    break;
                case PropKind.Skeleton when SlumpedSkeleton != null:
                    if ((face ?? NearestFace(pass, prop.Tile)) is { } bones)
                    {
                        Skeleton ??= SewerMarks.Lean(holder, SlumpedSkeleton, bones, pass.Margin, SkeletonLean, props, pass.Shade(bones.OpenRing));
                        LayBodyItems(holder, bones, pass, props);
                    }
                    else FloorClutter.AddStanding(holder, SlumpedSkeleton, centre, false, floorShade, _painter);
                    break;
                case PropKind.Sigil when SigilScene != null && (NamedFace(pass, prop) ?? face ?? NearestFace(pass, prop.Tile)) is { } wall:
                    var at = wall.Foot(pass.Margin) + Vector3.Up * SigilHeight + WallProps.Out(wall) * WallInset;
                    if (props.AddScene(SigilScene, wall, at, pass.Shade(wall.OpenRing), track: false) is SewerSigil sigil) Sigil ??= sigil;
                    break;
                case PropKind.Sluice when (SluiceLeverModel != null || SluiceLever != null) && (NamedFace(pass, prop) ?? face ?? NearestFace(pass, prop.Tile)) is { } wall:
                    if (SluiceLeverModel != null) AddModel(holder, SluiceLeverModel, OnWall(wall, pass.Margin, SluiceLeverLift).ScaledLocal(Vector3.One * SluiceLeverScale));
                    else props.AddSprite("SluiceLever", SluiceLever!, wall, pass.Margin, 0f, 0f, pass.Shade(wall.OpenRing), onWall: false);
                    break;
                case PropKind.Grate when FloorGrate != null:
                    FloorClutter.AddDecal(holder, FloorGrate, centre, 0, floorShade, _painter);
                    break;
                case PropKind.Brazier when BrazierScene != null:
                    PlaceBrazier(pass, holder, prop.Tile, centre);
                    break;
            }
        }
    }

    /// <summary>A prop model under <paramref name="holder"/>, shaded by the room through the painter.</summary>
    private void AddModel(Node3D holder, PackedScene scene, Transform3D at, bool clipBehindWall = false)
    {
        if (scene.Instantiate() is not Node3D model) return;
        model.Transform = at;
        holder.AddChild(model);
        _painter?.PaintModel(model, clipBehindWall);
    }

    public override void PullLever(Vector2I tile, float seconds)
    {
        if (WallPropBy(tile) is SluiceLever lever) lever.Pull(seconds);
    }

    public override Node3D? WallPropBy(Vector2I tile)
    {
        // A prop line names the wall tile; the party stands on the floor tile before it.
        foreach (var site in _interactables)
            if ((site.What == SluiceWhat || site.What == SigilWhat) && SewerSites.Chebyshev(site.Tile, tile) <= 1 && site.Node.GetChildCount() > 0)
                return site.Node.GetChild(0) as Node3D;
        return null;
    }

    public override Node3D? ThingAt(Vector2I tile) => Site(tile, 0, ChestWhat) ?? WallPropBy(tile) ?? Site(tile, 1, SkeletonWhat);

    public override Node3D? ClimbAt(Vector2I tile) => Site(tile, 0, "ladder", "stairs", "hatch");

    private Node3D? Site(Vector2I tile, int reach, params string[] kinds) =>
        _interactables.FirstOrDefault(site => kinds.Contains(site.What) && SewerSites.Chebyshev(site.Tile, tile) <= reach && site.Node.GetChildCount() > 0).Node;

    private static readonly string SkeletonWhat = PropKind.Skeleton.ToString().ToLowerInvariant();
    private static readonly string SluiceWhat = PropKind.Sluice.ToString().ToLowerInvariant();
    private static readonly string SigilWhat = PropKind.Sigil.ToString().ToLowerInvariant();

    private ShaderMaterial? _archOpening;

    /// <summary>The dark inside of a stair mouth: a quad cut to the arch, flush in the opening.</summary>
    private void AddArchOpening(Node3D holder, WallFace wall, int margin)
    {
        if (ArchOpeningShader == null) return;
        if (_archOpening == null)
        {
            _archOpening = new ShaderMaterial { Shader = ArchOpeningShader };
            _archOpening.SetShaderParameter(ArchSizeUniform, ArchOpeningSize);
            _archOpening.SetShaderParameter(ArchSpringUniform, ArchOpeningSpring);
            _archOpening.SetShaderParameter(ArchColorUniform, ArchOpeningColor);
        }
        holder.AddChild(new MeshInstance3D
        {
            Name = "ArchOpening",
            Mesh = new QuadMesh { Size = ArchOpeningSize },
            MaterialOverride = _archOpening,
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            Transform = new Transform3D(Basis.LookingAt(-WallProps.Out(wall), Vector3.Up),
                wall.Foot(margin) + Vector3.Up * (ArchOpeningSize.Y * 0.5f) + WallProps.Out(wall) * WallInset * 0.5f),
        });
    }

    private const string ArchSizeUniform = "opening_size";
    private const string ArchSpringUniform = "spring_height";
    private const string ArchColorUniform = "opening_color";

    /// <summary>Where a wall prop model goes: its origin on the wall face, <paramref name="lift"/>
    /// metres above the floor, its front (−Z) turned out of the wall.</summary>
    private static Transform3D OnWall(WallFace face, int margin, float lift)
        => new(Basis.LookingAt(WallProps.Out(face), Vector3.Up), face.Foot(margin) + Vector3.Up * lift);

    /// <summary>The chest model's front faces −Z: turn it to face away from its wall, or toward +Z
    /// with no wall.</summary>
    private static Basis ChestFacing(PropSite prop)
    {
        var away = prop.Side == ClimbSite.NoWall ? new Vector3(0f, 0f, 1f) : new Vector3(-prop.ToWall.X, 0f, -prop.ToWall.Y);
        // Basis.LookingAt turns local −Z toward its target.
        return Basis.LookingAt(away, Vector3.Up);
    }

    /// <summary>A node for one interactable's sprites, listed in <see cref="Interactables"/>. Its tile
    /// takes no floor clutter and wall props keep their gap from it.</summary>
    private Node3D Holder(Pass pass, Vector2I tile, string what)
    {
        var holder = new Node3D { Name = $"Interactable_{what}_{tile.X}_{tile.Y}" };
        _props!.AddChild(holder);
        _interactables.Add(new PlacedInteractable(tile, what, holder));
        var skirt = Skirt(pass, tile);
        pass.Reserved.Add(new PF2eVec(skirt.X, skirt.Y));
        pass.Taken.Add(TileCentre(pass, tile));
        return holder;
    }

    /// <summary>The face of the wall one <paramref name="toWall"/> step from the floor tile, looking
    /// back onto it, or null when there is none.</summary>
    private static WallFace? FaceBeside(Pass pass, Vector2I tile, Vector2I toWall)
    {
        var open = Skirt(pass, tile);
        var wall = open + toWall;
        var face = pass.Faces.FirstOrDefault(f => f.Wall.x == wall.X && f.Wall.y == wall.Y && f.Open.x == open.X && f.Open.y == open.Y);
        return face == default ? null : face;
    }

    /// <summary>The face a sigil or sluice line names: its wall tile and the side that looks onto
    /// the floor, as a torch line does. Null when that tile has no such face.</summary>
    private static WallFace? NamedFace(Pass pass, PropSite prop)
    {
        var wall = Skirt(pass, prop.Tile);
        var face = pass.Faces.FirstOrDefault(f => f.Wall.x == wall.X && f.Wall.y == wall.Y && f.Normal == prop.ToWall);
        return face == default ? null : face;
    }

    /// <summary>The wall face nearest the floor tile: one looking onto it first, then one looking
    /// onto a neighbour.</summary>
    private static WallFace? NearestFace(Pass pass, Vector2I tile)
    {
        var open = Skirt(pass, tile);
        var face = pass.Faces.Where(f => SewerSites.Chebyshev(new Vector2I(f.Open.x, f.Open.y), open) <= 1)
            .OrderBy(f => SewerSites.Chebyshev(new Vector2I(f.Open.x, f.Open.y), open))
            .ThenBy(f => f.Wall.y).ThenBy(f => f.Wall.x).FirstOrDefault();
        return face == default ? null : face;
    }

    private static Vector2I Skirt(Pass pass, Vector2I board) => board + new Vector2I(pass.Margin, pass.Margin);

    private static Vector3 TileCentre(Pass pass, Vector2I board)
        => new(board.X + 0.5f, pass.FloorY(Skirt(pass, board)), board.Y + 0.5f);
}
