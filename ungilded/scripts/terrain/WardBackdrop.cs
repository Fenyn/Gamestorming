using PF2e.MapGen;
using Ungilded.Data;

namespace Ungilded.Terrain;

/// <summary>The lower ward stands under the open sky, but its blocked tiles hold houses, which its landmark scene brings.
/// So it counts as open country with no trees in its stage (scenes/world/ward_stage.tscn).</summary>
public static class WardBackdrop
{
    public static readonly BackdropThemeDefinition Ward = new()
    {
        BiomeId = WardTheme.Ward.BiomeId,
        WallsAreTrees = true,
        Particles = BackdropParticleKind.Motes,
        MoteGain = 1.9f,
        MoteCount = 40,
        Skirt = new SkirtStyle
        {
            HillAmplitudeElevations = 0f,
            RiverMeander = 0f,
            GroundSurface = SurfaceType.Dirt,
            DifficultSurface = SurfaceType.Dirt,
            WallSurface = SurfaceType.Dirt,
        },
    };
}
