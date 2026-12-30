using System.Linq;
using Godot;

namespace Ungilded.Look;

/// <summary>
/// One shadow map for the whole view, in every look. With Godot's splits, the maps change at fixed distances from the camera and
/// each has its own detail, so thin shadows came and went as the camera moved. The split settings in a look scene only give the
/// softness its shadows were authored with.
/// </summary>
public partial class LookScene
{
    /// <summary>Metres from the camera to which the directional lights cast shadows.</summary>
    [Export] public float ShadowReach { get; set; } = 100f;

    /// <summary>Share of the authored normal bias that is kept. The full bias eats the shadows of small things on the wide map.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float ShadowBiasShare { get; set; } = 0.5f;

    private bool _steady;

    /// <summary>Give the look's directional lights one shadow map. A look read for its values (<see cref="BlendTo"/>,
    /// <see cref="SetDay"/>) needs it too, since the softness changes with the map.</summary>
    private void SteadyShadows()
    {
        if (_steady) return;
        _steady = true;
        foreach (var light in GetChildren().OfType<DirectionalLight3D>())
        {
            if (!light.ShadowEnabled || light.DirectionalShadowMode == DirectionalLight3D.ShadowMode.Orthogonal) continue;
            // Godot measures the blur in texels of the first split. Four splits have half the texels across, two have about two thirds.
            float texels = light.DirectionalShadowMode == DirectionalLight3D.ShadowMode.Parallel4Splits ? 2f : 1.5f;
            light.ShadowBlur *= texels * light.DirectionalShadowSplit1 * light.DirectionalShadowMaxDistance / ShadowReach;
            light.ShadowNormalBias *= ShadowBiasShare;
            light.DirectionalShadowMode = DirectionalLight3D.ShadowMode.Orthogonal;
            light.DirectionalShadowMaxDistance = ShadowReach;
        }
    }
}
