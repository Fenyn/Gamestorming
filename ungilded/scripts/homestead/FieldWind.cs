using Godot;
using Ungilded.Props;
using Ungilded.Terrain;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Moves the grass and the trees that the ground builds for itself, once the field stands. The plants placed in the
/// details scene carry their own sway.</summary>
public partial class FieldWind : Node
{
    private static readonly StringName Sway = "sway";

    [Export] public FieldSegment Field { get; set; } = null!;

    /// <summary>Metres of sway at one metre up.</summary>
    [Export] public float Grass { get; set; } = 0.12f;
    [Export] public float Trees { get; set; } = 0.012f;

    private string _screen = "";

    /// <summary>Each map is built when the party comes to it.</summary>
    public override void _Process(double delta)
    {
        if (Field.Floor.ActiveScreen == _screen) return;
        _screen = Field.Floor.ActiveScreen;
        Bend(Field, false);
    }

    private void Bend(Node node, bool tree)
    {
        if (node is DecorScatter scatter)
        {
            foreach (var patch in scatter.Models) patch.SetInstanceShaderParameter(Sway, Grass);
            return;
        }
        tree |= node is TreeProp or WoodsBatch;
        if (tree && node is GeometryInstance3D model and not SpriteBase3D) model.SetInstanceShaderParameter(Sway, Trees);
        // GetChildren would leave thousands of arrays to the finalizer, which can crash when the game closes.
        for (int i = 0; i < node.GetChildCount(); i++) Bend(node.GetChild(i), tree);
    }
}
