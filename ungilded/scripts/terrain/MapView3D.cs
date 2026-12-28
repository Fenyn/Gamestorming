using System;
using System.Collections.Generic;
using Godot;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// Scene-side holder for one generated battle map: the terrain MeshInstance3D and the static body
/// carrying its trimesh collider.
///
///     MapView3D
///       ├─ Terrain      (MeshInstance3D, materials baked on the mesh)
///       └─ TerrainBody  (StaticBody3D, layer "Terrain") └─ TerrainShape (CollisionShape3D, trimesh)
///
/// Built in code rather than from a .tscn because the content is per-encounter (mirroring how
/// <c>GridOverlay3D</c> pools its highlights). Deliberately dumb: no rules, no per-tile nodes —
/// gameplay queries go to the BattleGrid and picking goes through the single trimesh.
/// Standalone-safe: with no layout it builds nothing.
/// </summary>
[Tool]
public partial class MapView3D : Node3D
{
    /// <summary>Physics layer the terrain body is placed on — <c>3d_physics/layer_1="Terrain"</c>
    /// in project.godot. Whatever picks the terrain must cast against the same layer.</summary>
    [Export] public uint CollisionLayer { get; set; } = 1;

    private const string TerrainNodeName = "Terrain";

    /// <summary>See <see cref="TerrainStage.GroundCasts"/>.</summary>
    public bool GroundCasts { get; init; } = true;
    private const string BodyNodeName = "TerrainBody";
    private const string ShapeNodeName = "TerrainShape";

    /// <summary>The layout currently rendered, or null when empty.</summary>
    public MapLayout? Layout { get; private set; }

    /// <summary>Surfaces on the built visual mesh. 0 when empty. Diagnostics only.</summary>
    public int SurfaceCount { get; private set; }

    /// <summary>
    /// Replace the terrain with a mesh of <paramref name="shape"/>, in steps (<see cref="StagedWork"/>).
    /// Each build gets a fresh collision shape — trimesh shapes are never shared between maps.
    ///
    /// <paramref name="options"/> says where the layout sits and which tiles are gridded. This node
    /// is moved to the named world origin, so a skirted layout (board + halo) puts the BOARD's tile
    /// (0,0) back on the world origin and every grid-space call site keeps its meaning.
    ///
    /// <paramref name="collision"/> is the pick surface, three corners per triangle: the same tiles with
    /// the walls the camera may cut lowered to their stubs, so a click lands on the tile it shows
    /// rather than on a wall that is not drawn.
    /// </summary>
    internal IEnumerable<Func<bool>?> BuildSteps(TerrainBuildContext shape, GroundSheet? ground, TerrainMeshOptions options,
        Vector3[] collision)
    {
        Clear();
        Position = new Vector3(options.WorldOrigin.X, 0f, options.WorldOrigin.Y);

        var mesh = new ArrayMesh { ResourceName = $"terrain_{shape.Layout.Name ?? "map"}" };
        foreach (int _ in TerrainMeshBuilder.AddSurfaces(mesh, shape, ground, options)) yield return null;
        _terrain = new MeshInstance3D { Name = TerrainNodeName, Mesh = mesh };
        if (!GroundCasts) _terrain.CastShadow = GeometryInstance3D.ShadowCastingSetting.Off;
        AddChild(_terrain);
        yield return null;

        var body = new StaticBody3D
        {
            Name = BodyNodeName,
            CollisionLayer = this.CollisionLayer,
            // Terrain is queried, never querying: it needs no mask of its own.
            CollisionMask = 0,
        };
        body.AddChild(new CollisionShape3D
        {
            Name = ShapeNodeName,
            Shape = new ConcavePolygonShape3D { Data = collision },
        });
        AddChild(body);

        Layout = shape.Layout;
        SurfaceCount = mesh.GetSurfaceCount();
    }

    private MeshInstance3D? _terrain;

    /// <summary>Fog-of-war brightness for the terrain shaders' <c>room_light</c> uniform.</summary>
    public void SetLight(float light) => _terrain?.SetInstanceShaderParameter("room_light", light);

    /// <summary>Drop the current terrain and collider.</summary>
    public void Clear()
    {
        this.ClearChildren();
        _terrain = null;
        Position = Vector3.Zero;
        Layout = null;
        SurfaceCount = 0;
    }
}
