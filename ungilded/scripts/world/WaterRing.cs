using Godot;
using Ungilded.Fx;

namespace Ungilded.World;

/// <summary>Two flat rings that spread on the water and fade, with a few drops, where an animal goes in or takes off.</summary>
public partial class WaterRing : OneShotFx
{
    private static readonly NodePath Age = "instance_shader_parameters/age";

    protected override void Build(Tween tween)
    {
        var rings = GetNode<MeshInstance3D>("%Rings");
        rings.Scale = Vector3.One * FxScale;
        tween.TweenProperty(rings, Age, 1f, Lifetime).From(0f);
        GetNode<GpuParticles3D>("%Drops").Restart();
    }
}
