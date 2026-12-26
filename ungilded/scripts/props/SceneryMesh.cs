using Godot;

namespace Ungilded.Props;

/// <summary>A picture in a scene that a 3D model stands in for while <see cref="SceneryCatalog.On"/> is set.</summary>
public partial class SceneryMesh : MeshInstance3D
{
    [Export] public Mesh? Model { get; set; }
    [Export] public Material? ModelMaterial { get; set; }

    public override void _Ready()
    {
        if (!SceneryCatalog.On || Model == null) return;
        Mesh = Model;
        MaterialOverride = ModelMaterial;
    }
}
