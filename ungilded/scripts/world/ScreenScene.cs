using System.Linq;
using Godot;
using Ungilded.Look;
using Ungilded.Content;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// One field screen: a room painted as a <see cref="GridMap"/> (%Cells), rendered by a
/// <see cref="TerrainStage"/> (%Stage), with its exits (%Exits) and story spots (%Spots).
///
/// Coordinates: GridMap cell (cx, level, cz) is layout tile (cx − Origin.x, cz − Origin.y), where
/// Origin is the minimum painted (cx, cz). Cells sit at the screen root with no transform, so a cell
/// spans root-local x cx..cx+1 and z cz..cz+1. The stage renders layout tile (0, 0) at its own
/// origin, so a build moves %Stage to (Origin.x, 0, Origin.y) and the rendered tiles land on their
/// cells. A tile centre in root-local space is <see cref="TileCentre"/>:
/// (tile.x + Origin.x + 0.5, height, tile.y + Origin.y + 0.5). With cells painted from (0, 0) the
/// stage stays at the root and this is <see cref="GridSpace.GridToWorld(PF2eVec, TerrainHeightMap)"/>.
///
/// In the editor the two tool buttons build the preview or show the cells. Built nodes have no
/// owner, so they never save into the scene, and leaving the tree clears them. At runtime
/// <see cref="_Ready"/> builds and hides the cells.
/// </summary>
[Tool]
public partial class ScreenScene : Node3D
{
    [Export] public string ScreenId { get; set; } = "";

    [Export] public string BiomeId { get; set; } = SewerBoard.BiomeId;

    [Export] public int Seed { get; set; }

    [Export] public string StartExit { get; set; } = "";

    /// <summary>The camera's start yaw on this screen, degrees, a multiple of 90 off the diagonal grid.</summary>
    [Export] public float StartYaw { get; set; } = 45f;

    /// <summary>The floor the screen stands on (<c>floor:</c> header): 0 the ground floor, negative
    /// below, positive above. Screens on one floor share one merged terrain.</summary>
    [Export] public int Floor { get; set; }

    /// <summary>False when a <see cref="FieldSegment"/> hosts this screen and builds one stage for
    /// all of its rooms. The editor buttons ignore it.</summary>
    [Export] public bool BuildsOwnStage { get; set; } = true;

    [ExportToolButton("Rebuild preview")]
    public Callable RebuildPreviewButton => Callable.From(Rebuild);

    [ExportToolButton("Show cells")]
    public Callable ShowCellsButton => Callable.From(ShowCells);

    public GridMap Cells => GetNode<GridMap>("%Cells");

    public Node3D Exits => GetNode<Node3D>("%Exits");

    public Node3D Spots => GetNode<Node3D>("%Spots");

    /// <summary>The authored torch marks, or null when the screen leaves torches to the dressing.</summary>
    public Node3D? Torches => GetNodeOrNull<Node3D>("%Torches");

    /// <summary>The authored prop marks, or null when the screen has none.</summary>
    public Node3D? Props => GetNodeOrNull<Node3D>("%Props");

    /// <summary>Parent of the <see cref="RoamerMark"/> nodes, or null for a screen with none.</summary>
    public Node3D? Roamers => GetNodeOrNull<Node3D>("%Roamers");

    /// <summary>Parent of the <see cref="PackMark"/> nodes, or null for a screen with none.</summary>
    public Node3D? Packs => GetNodeOrNull<Node3D>("%Packs");

    /// <summary>The stage, or null when its script is not loaded (in the editor, a non-tool
    /// <see cref="TerrainStage"/> is a placeholder).</summary>
    public TerrainStage? Stage => GetNodeOrNull<TerrainStage>("%Stage");

    /// <summary>The definition of the last build, or null before one.</summary>
    public ScreenDefinition? Definition { get; private set; }

    public override void _Ready()
    {
        if (Engine.IsEditorHint() || !BuildsOwnStage) return;
        Rebuild();
    }

    public override void _ExitTree()
    {
        if (Engine.IsEditorHint()) Stage?.Clear();
    }

    /// <summary>Root-local centre of layout tile <paramref name="tile"/>, standing on the built terrain.</summary>
    public Vector3 TileCentre(PF2eVec tile)
    {
        var origin = Definition?.Origin ?? new PF2eVec(0, 0);
        var heights = Stage?.HeightMap ?? TerrainHeightMap.Flat;
        return GridSpace.GridToWorld(tile, heights) + new Vector3(origin.x, 0f, origin.y);
    }

    private void Rebuild()
    {
        var stage = Stage;
        if (stage == null)
        {
            GD.PushError($"[ScreenScene] '{ScreenId}': %Stage has no loaded TerrainStage script; nothing built.");
            return;
        }

        var def = GridMapLayoutReader.Read(this);
        Definition = def;
        stage.Position = new Vector3(def.Origin.x, 0f, def.Origin.y);
        // A screen alone is dressed as a field, as in a segment: its torch tiles are already board
        // tiles, and with any torch line the whole screen places its torches by hand.
        stage.FieldDressing = true;
        stage.TorchMode = TorchMode.AuthoredOnly;
        stage.FieldTorches = def.Torches;
        stage.FieldAuthoredRooms = def.Torches.Count > 0
            ? new[] { new Rect2I(0, 0, def.Layout.Width, def.Layout.Height) }
            : null;
        stage.FieldProps = FieldSites.Props(def, def.Layout, tile => tile).ToList();
        stage.FieldClimbs = FieldSites.UnknownClimbs(def).Concat(FieldSites.StreetClimbs(def, def.Layout, tile => tile)).ToList();
        stage.Build(def.Layout, def.BiomeId, def.Layout.Width, def.Layout.Height, def.Halo);
        Cells.Visible = false;
    }

    private void ShowCells()
    {
        Stage?.Clear();
        Cells.Visible = true;
    }
}
