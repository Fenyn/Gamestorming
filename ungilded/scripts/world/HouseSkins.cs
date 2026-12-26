using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>The copies of a house's materials that can thin out in dots (house_dissolve.gdshaderinc). A part wears them only while
/// it changes or somebody stands behind it. Saved materials are not touched.</summary>
public sealed class HouseSkins
{
    private const string Hook = "DISSOLVES", Always = "house_dissolve.gdshaderinc", First = "shader_type spatial;", Body = "res://assets/shaders/house_copy.gdshaderinc";

    private readonly Dictionary<Material, Material> _copies = new();
    private readonly Dictionary<string, Shader> _shaders = new();
    private Vector4[] _holes = System.Array.Empty<Vector4>();
    private int _holeCount;

    /// <param name="on">The mesh that wears it, for the warning.</param>
    public Material? Of(Material? own, Node? on = null)
    {
        if (own == null) return null;
        if (_copies.TryGetValue(own, out var known)) return known;
        Material? copy = own switch
        {
            StandardMaterial3D plain => Plain(plain),
            ShaderMaterial { Shader: { } shader } skin when shader.Code.Contains(Hook) => Hooked(skin),
            // A piece that fades by itself wears its own copies while somebody is behind it, and those dissolve as they are.
            ShaderMaterial { Shader: { } shader } when shader.Code.Contains(Always) => own,
            _ => null,
        };
        if (copy == own) return _copies[own] = own;
        if (copy == null)
        {
            GD.PushWarning($"[Houses] {(own.ResourcePath == "" ? own.GetClass() : own.ResourcePath)} on {on?.GetPath()} cannot dissolve. Use a StandardMaterial3D, or a shader with the {Hook} lines of cut_room.gdshader.");
            return _copies[own] = own;
        }
        SetHoles((ShaderMaterial)copy);
        return _copies[own] = copy;
    }

    /// <summary>Grains too small to see that wear each copy once, on a mesh of the kind it is for. The game compiles a shader when it is
    /// first drawn, and without them the first cut would stand still for a tenth of a second. Free them after some frames.</summary>
    public Node3D Grains(IEnumerable<MeshInstance3D> meshes, IEnumerable<(MeshInstance3D Mesh, Material Over)> overlaid)
    {
        var grains = new Node3D { Name = "Grains" };
        var seen = new HashSet<(Material?, ulong)>();
        foreach (var mesh in meshes)
            for (int i = 0; i < mesh.Mesh.GetSurfaceCount(); i++)
            {
                var own = mesh.GetActiveMaterial(i);
                if (own == null || !seen.Add((own, Format(mesh.Mesh, i)))) continue;
                var grain = Grain(grains, mesh.Mesh);
                for (int k = 0; k < mesh.Mesh.GetSurfaceCount(); k++) grain.SetSurfaceOverrideMaterial(k, Of(mesh.GetActiveMaterial(k), mesh));
            }
        foreach (var (mesh, over) in overlaid)
            if (seen.Add((over, Format(mesh.Mesh, 0)))) Grain(grains, mesh.Mesh).MaterialOverlay = Of(over, mesh);
        return grains;
    }

    private static ulong Format(Mesh mesh, int surface) => mesh is ArrayMesh made ? (ulong)made.SurfaceGetFormat(surface) : 0;

    private static MeshInstance3D Grain(Node3D under, Mesh mesh)
    {
        var grain = new MeshInstance3D { Mesh = mesh, Scale = Vector3.One * 0.0005f };
        under.AddChild(grain);
        return grain;
    }

    /// <param name="holes">As long as the list in house_dissolve.gdshaderinc.</param>
    public void SetHoles(Vector4[] holes, int count)
    {
        if (count == 0 && _holeCount == 0) return;
        (_holes, _holeCount) = (holes, count);
        foreach (var copy in _copies.Values.OfType<ShaderMaterial>()) SetHoles(copy);
    }

    private void SetHoles(ShaderMaterial copy)
    {
        copy.SetShaderParameter("hole_count", _holeCount);
        if (_holeCount > 0) copy.SetShaderParameter("holes", _holes);
    }

    private ShaderMaterial Hooked(ShaderMaterial own)
    {
        var copy = (ShaderMaterial)own.Duplicate();
        copy.Shader = Made(own.Shader.Code.Replace(First, $"{First}\n#define {Hook}"));
        return copy;
    }

    private ShaderMaterial Plain(StandardMaterial3D own)
    {
        bool glows = own.ShadingMode == BaseMaterial3D.ShadingModeEnum.Unshaded, blends = own.Transparency == BaseMaterial3D.TransparencyEnum.Alpha;
        string culls = own.CullMode switch
        {
            BaseMaterial3D.CullModeEnum.Disabled => "cull_disabled",
            BaseMaterial3D.CullModeEnum.Front => "cull_front",
            _ => "cull_back",
        };
        string code = $"{First}\nrender_mode {culls}{(glows ? ", unshaded" : "")};\n";
        if (own.Uv1Triplanar && own.Uv1WorldTriplanar) code += "#define TRIPLANAR\n";
        if (blends) code += "#define BLENDS\n";
        var copy = new ShaderMaterial { Shader = Made($"{code}#include \"{Body}\"\n"), RenderPriority = own.RenderPriority };
        copy.SetShaderParameter("albedo", own.AlbedoColor);
        if (own.AlbedoTexture != null) copy.SetShaderParameter("albedo_texture", own.AlbedoTexture);
        copy.SetShaderParameter("uv_scale", own.Uv1Scale);
        copy.SetShaderParameter("scissor", own.Transparency == BaseMaterial3D.TransparencyEnum.AlphaScissor ? own.AlphaScissorThreshold : 0f);
        copy.SetShaderParameter("vertex_colour", own.VertexColorUseAsAlbedo);
        copy.SetShaderParameter("roughness", own.Roughness);
        copy.SetShaderParameter("specular", own.MetallicSpecular);
        copy.SetShaderParameter("metallic", own.Metallic);
        return copy;
    }

    private Shader Made(string code) => _shaders.TryGetValue(code, out var known) ? known : _shaders[code] = new Shader { Code = code };
}
