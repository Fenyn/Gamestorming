using Godot;
using Ungilded.Props;
using Ungilded.World;

namespace Ungilded.Freeplay;

/// <summary>A model in a dungeon room, with a second state for after its use.</summary>
public partial class DungeonModel : Node3D
{
    /// <summary>The prop mesh shader, so the model takes the look's halo like the other props.</summary>
    [Export] public Shader? MeshShader { get; set; }
    /// <summary>Shown until it is used, and from then on. Either can be empty.</summary>
    [Export] public Node3D? Before { get; set; }
    [Export] public Node3D? After { get; set; }

    /// <summary>Stone that is laid in the brick of the room it stands in.</summary>
    [Export] public GateMasonry? Stone { get; set; }

    /// <summary>Metres above the floor the key cue floats over it, or 0 for the field's own height.</summary>
    [Export] public float CueHeight { get; set; }

    private bool _used;

    public bool Used
    {
        get => _used;
        set
        {
            _used = value;
            if (Before != null) Before.Visible = !value || After == null;
            if (After != null) After.Visible = value;
        }
    }

    public override void _Ready()
    {
        new DecorPainter(null, null, MeshShader).PaintModel(this);
        Used = _used;
    }
}
