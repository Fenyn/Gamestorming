using System.Collections.Generic;
using Godot;

namespace Ungilded.Props;

/// <summary>
/// Sets how a decor sprite takes the look's halo. With a shader (decor_sprite.gdshader, or
/// decor_sprite_blend.gdshader for a see-through <see cref="DecorSprite.Tint"/>) the sprite draws
/// through a shared material that shades it per pixel by the halo, so it dims with the floor when
/// the lit rect moves. Without one, its modulate takes the shade worked out at dress time. One
/// material per texture, billboard mode and blend, kept for the painter's life.
/// </summary>
public sealed class DecorPainter
{
    private const string TextureUniform = "sprite_tex";
    private const string BillboardUniform = "billboard_y";
    private const string FrontOnlyUniform = "front_only";

    private readonly Shader? _opaque;
    private readonly Shader? _blend;
    private readonly Dictionary<(Texture2D, bool, bool, bool), ShaderMaterial> _materials = new();

    public DecorPainter(Shader? opaque, Shader? blend, Shader? mesh = null)
    {
        _opaque = opaque;
        _blend = blend;
        _mesh = mesh;
    }

    /// <summary>Shade and tint <paramref name="sprite"/> drawn from <paramref name="def"/>: through
    /// the halo shader when there is one, else by <paramref name="shade"/>. A
    /// <paramref name="billboardY"/> sprite turns about Y to the camera. An opaque
    /// <paramref name="frontOnly"/> sprite does not show from behind.</summary>
    public void Paint(Sprite3D sprite, DecorSprite def, float shade, bool billboardY = false, bool frontOnly = false)
    {
        var tint = def.Tint;
        bool blend = tint.A < 1f && _blend != null;
        var shader = blend ? _blend : _opaque;
        if (shader == null || sprite.Texture == null)
        {
            Bake(sprite, def, shade);
            return;
        }
        sprite.Modulate = tint;
        var key = (sprite.Texture, billboardY, blend, frontOnly);
        if (!_materials.TryGetValue(key, out var material))
        {
            material = new ShaderMaterial { Shader = shader };
            material.SetShaderParameter(TextureUniform, sprite.Texture);
            material.SetShaderParameter(BillboardUniform, billboardY);
            if (!blend) material.SetShaderParameter(FrontOnlyUniform, frontOnly);
            _materials[key] = material;
        }
        sprite.MaterialOverride = material;
    }

    /// <summary>Give every lit, textured surface of a prop model the halo-taking mesh shader, one
    /// shared material per albedo texture. Unshaded surfaces (the dark void inside a pipe or a
    /// passage) keep their own material. Without the mesh shader the model is left as imported.</summary>
    /// <remarks>With <paramref name="clipBehindWall"/> everything behind the model's wall plane is
    /// dropped, void surfaces included, for a prop whose passage the solid wall would cut through.</remarks>
    public void PaintModel(Node root, bool clipBehindWall = false)
    {
        if (_mesh == null) return;
        Texture2D? last = null;
        var voids = new List<(MeshInstance3D Mesh, int Surface)>();
        foreach (var node in root.FindChildren("*", nameof(MeshInstance3D), true, false))
        {
            if (node is not MeshInstance3D mesh || mesh.Mesh == null) continue;
            for (int s = 0; s < mesh.Mesh.GetSurfaceCount(); s++)
            {
                if (mesh.GetActiveMaterial(s) is not BaseMaterial3D own) continue;
                if (own.AlbedoTexture is not { } texture || own.ShadingMode == BaseMaterial3D.ShadingModeEnum.Unshaded)
                {
                    voids.Add((mesh, s));
                    continue;
                }
                mesh.SetSurfaceOverrideMaterial(s, MeshMaterial(texture, clipBehindWall));
                last = texture;
            }
        }
        if (clipBehindWall && last != null)
            foreach (var (mesh, s) in voids) mesh.SetSurfaceOverrideMaterial(s, MeshMaterial(last, clip: true));
    }

    private ShaderMaterial MeshMaterial(Texture2D texture, bool clip)
    {
        if (_meshMaterials.TryGetValue((texture, clip), out var material)) return material;
        material = new ShaderMaterial { Shader = _mesh };
        material.SetShaderParameter(MeshTextureUniform, texture);
        material.SetShaderParameter(ClipUniform, clip);
        _meshMaterials[(texture, clip)] = material;
        return material;
    }

    private const string MeshTextureUniform = "albedo_tex";
    private const string ClipUniform = "clip_behind_wall";
    private readonly Shader? _mesh;
    private readonly Dictionary<(Texture2D, bool), ShaderMaterial> _meshMaterials = new();

    /// <summary>Paint through <paramref name="painter"/>, or bake the shade when there is none.</summary>
    public static void Paint(DecorPainter? painter, Sprite3D sprite, DecorSprite def, float shade, bool billboardY = false, bool frontOnly = false)
    {
        if (painter != null) painter.Paint(sprite, def, shade, billboardY, frontOnly);
        else Bake(sprite, def, shade);
    }

    private static void Bake(Sprite3D sprite, DecorSprite def, float shade)
    {
        var tint = def.Tint;
        sprite.Modulate = new Color(tint.R * shade, tint.G * shade, tint.B * shade, tint.A);
    }
}
