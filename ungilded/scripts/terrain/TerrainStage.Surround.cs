using System;
using System.Collections.Generic;
using Ungilded.Data;
using Ungilded.Look;
using Godot;
using PF2e.MapGen.Biomes;

namespace Ungilded.Terrain;

/// <summary>The pieces of <see cref="TerrainStage"/> around the terrain itself: the look, the
/// backdrop, the wall cutaway, the tree fader and the placeholder floor.</summary>
public partial class TerrainStage
{
    /// <summary>Switch this stage's lighting setup on or off. A host that borrows another scene's
    /// ground (a dungeon-hosted fight) turns it off so the other scene's look applies.</summary>
    public void SetLookActive(bool active) => _look?.SetActive(active);

    /// <summary>Draw this stage again as it was, after another one in the same world has been up: its look and its cut.</summary>
    public void TakeBack()
    {
        SetLookActive(true);
        _cutaway?.TakeBack();
    }

    /// <summary>The <see cref="Looks"/> entry for the builds from now on, in place of the biome's own; empty for that one.</summary>
    public string LookId { get; set; } = "";

    /// <summary>The time of day, 0 noon to 1 dusk, for a look that passes into a later one (<see cref="LookScene.LaterLook"/>).</summary>
    public float DayShare
    {
        get => _dayShare;
        set
        {
            _dayShare = value;
            _look?.SetDay(value, fresh: false);
        }
    }

    private float _dayShare;

    /// <summary>Instance the biome's lighting setup, reusing the current one when the biome maps to
    /// the same scene, and fit its fog to the board.</summary>
    private void ApplyLook(string? biomeId, int width, int height)
    {
        var source = biomeId != null && Looks.TryGetValue(LookId.Length > 0 ? LookId : biomeId, out var scene) ? scene : DefaultLook;
        if (source != _lookSource)
        {
            _look?.SetActive(false);
            _look?.QueueFree();
            _look = source?.Instantiate<LookScene>();
            _lookSource = source;
            if (_look != null) AddChild(_look);
        }
        _look?.SetActive(true);
        _look?.SetDay(_dayShare, fresh: true);
        _look?.FitBoard(width, height);
        if (Neighbours != null) _look?.HazeFrom(HazeBeginMetres, HazeEndMetres, HazeShare);
        // Board tile (0, 0) sits on this stage's own origin; the halo shading starts past the far edge.
        var at = WorldXZ;
        RenderingServer.GlobalShaderParameterSet(LookScene.BoardRectGlobal, new Vector4(at.X - (_look?.LitWestMetres ?? 0f), at.Y, at.X + width, at.Y + height));
    }

    /// <summary>Move the light to the <see cref="Looks"/> entry <paramref name="id"/> over <paramref name="seconds"/>, with nothing
    /// built again. The next build under that look starts from it.</summary>
    public bool BlendLook(string id, float seconds)
    {
        if (_look == null || !Looks.TryGetValue(id, out var scene)) return false;
        LookId = id;
        if (scene == _lookSource) return true;
        _look.BlendTo(scene, seconds);
        _lookSource = scene;
        return true;
    }

    /// <summary>Fade <paramref name="tree"/>, which the host placed, out of the camera's way like the scattered ones.</summary>
    public void FadeWithOthers(Props.TreeProp tree) => _fader?.TrackPlaced(tree);

    /// <summary>World XZ of this stage's origin. The terrain shaders read world positions, while the
    /// board is built in stage space, so every world-space value the build hands a shader adds this.
    /// Zero for a stage at the world origin (combat, cutscenes).</summary>
    private Vector2 WorldXZ
    {
        get
        {
            var at = IsInsideTree() ? GlobalPosition : Position;
            return new Vector2(at.X, at.Z);
        }
    }

    private TreeFader AddFader()
    {
        var fader = new TreeFader { Name = "TreeFader" };
        AddChild(fader);
        return fader;
    }

    /// <summary>Switch the wall cutaway on for this build: stone caps on the stubs, the biome's
    /// ground colour under the masonry that drops away.</summary>
    private IEnumerable<Func<bool>?> ApplyCutaway(CutawayMap map, Vector2 origin, MapThemeDefinition theme, BackdropThemeDefinition backdrop)
    {
        if (_cutaway == null)
        {
            _cutaway = new TerrainCutaway { Name = "Cutaway" };
            AddChild(_cutaway);
        }
        var cap = MapMaterials.CutawayCap(theme, backdrop.CutawayCapShade, FieldDressing);
        yield return null;
        _cutaway.OpenRoom = OpenRoomCut;
        _cutaway.Configure(map, origin, theme.HeightScale, cap,
            MapMaterials.CutawayFloor(theme, backdrop.GroundPlaneColor, FieldDressing),
            MapMaterials.Wall(theme, backdrop.Skirt.WallSurface));
    }

    /// <summary>
    /// Dress the space around the board with far scenery. Reuses one backdrop node so a rebuild
    /// never stacks backdrops.
    /// </summary>
    private void ApplyBackdrop(string? biomeId, int width, int height)
    {
        if (_backdrop == null)
        {
            _backdrop = new Backdrop { Name = BackdropName };
            AddChild(_backdrop);
        }
        _backdrop.Apply(biomeId, Skirt, _skirtHeights, width, height, OutskirtsMistShader,
            _look == null ? null : ring => _look.HaloShade(ring), bareRoads: FieldDressing, bare: FieldBareTiles, usedFinds: UsedFinds, cutaway: _cutaway);
    }

    /// <summary>Keep the drifting dust inside <paramref name="room"/> (world metres), for a room with black around it.</summary>
    public void KeepMotesIn(Aabb room) => _backdrop?.KeepMotesIn(room);

    /// <summary>
    /// How far a tree or vault wall rises in the halo: the biome's own <c>WallHeight</c>, so the
    /// synthesized trees match the board's. An id the map-gen registry does not carry is a content
    /// bug — say so and fall back rather than lose the scene.
    /// </summary>
    private static int WallHeightFor(string biomeId)
    {
        try
        {
            return MapGenRegistry.GetBiome(biomeId).WallHeight;
        }
        catch (Exception e) when (e is KeyNotFoundException or ArgumentException)
        {
            GD.PushWarning(
                $"[TerrainStage] No map-gen biome '{biomeId}'; halo walls use {FallbackWallHeightUnits} units.");
            return FallbackWallHeightUnits;
        }
    }

    /// <summary>
    /// Size, place and show the placeholder floor for a flat board; hide it once real terrain is up.
    /// The floor mesh is sized from the board bounds so every dimension renders correctly — grid tile
    /// (x, y) spans world x..x+1 / y..y+1, so a WxH plane sits at the board centre. The checker shader
    /// works in world space and follows automatically.
    /// </summary>
    private void ApplyFloor(int width, int height)
    {
        if (_floor == null) return;

        if (Layout != null)
        {
            _floor.Visible = false;
            return;
        }

        if (_floor.Mesh is PlaneMesh floorPlane)
            floorPlane.Size = new Vector2(width, height);
        _floor.Position = GridSpace.BoardCenter(width, height);
        _floor.Visible = true;
    }
}
