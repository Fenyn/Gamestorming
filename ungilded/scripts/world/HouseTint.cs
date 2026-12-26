using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>Colours the walls and roofs of houses that were built in the same age. Lit panes keep their own colour.</summary>
public partial class HouseTint : Node
{
    /// <summary>House models, or single floors of one.</summary>
    [Export] public Node3D[] Parts { get; set; } = System.Array.Empty<Node3D>();

    [Export] public Color Tint { get; set; } = Colors.White;

    private readonly Dictionary<Material, StandardMaterial3D> _tinted = new();

    public override void _Ready()
    {
        foreach (var mesh in Parts.SelectMany(p => p.FindChildren("*", nameof(MeshInstance3D), owned: false).Append(p)).OfType<MeshInstance3D>())
            for (int i = 0; i < (mesh.Mesh?.GetSurfaceCount() ?? 0); i++)
                if (mesh.Mesh!.SurfaceGetMaterial(i) is StandardMaterial3D { ShadingMode: not BaseMaterial3D.ShadingModeEnum.Unshaded } skin)
                    mesh.SetSurfaceOverrideMaterial(i, Tinted(skin));
    }

    private StandardMaterial3D Tinted(StandardMaterial3D skin)
    {
        if (_tinted.TryGetValue(skin, out var made)) return made;
        made = (StandardMaterial3D)skin.Duplicate();
        made.AlbedoColor = skin.AlbedoColor * Tint;
        return _tinted[skin] = made;
    }
}
