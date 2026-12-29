using System;
using System.Collections.Generic;
using PF2e.MapGen;
using Ungilded.Data;

namespace Ungilded.Terrain;

/// <summary>What lies round the farm's rooms. Their props come from assets/rooms.</summary>
public static class FarmBackdrops
{
    /// <summary>The trees round each open room: hedges round the yard, copses along the stream, a loose line of old trees round the orchard.</summary>
    public static readonly IReadOnlyDictionary<string, Func<SkirtStyle, SkirtStyle>> Rings = new Dictionary<string, Func<SkirtStyle, SkirtStyle>>
    {
        ["farmyard"] = theme => theme with { ClearWays = true, TreeSalt = 101, TreeLineRing = 7, ThicketTiles = 6f, TreeDensityNear = 0.03f, TreeDensityFar = 0.07f },
        ["mill_stream"] = theme => theme with { ClearWays = true, TreeSalt = 211, TreeLineRing = 0, ThicketTiles = 4f, TreeDensityNear = 0.07f, TreeDensityFar = 0.13f },
        ["old_orchard"] = theme => theme with { ClearWays = true, TreeSalt = 307, TreeLineRing = 6, ThicketTiles = 9f, TreeDensityNear = 0.02f, TreeDensityFar = 0.06f },
        ["farm_lane"] = theme => theme with { ClearWays = true, TreeSalt = 401, TreeLineRing = 6, ThicketTiles = 7f, TreeDensityNear = 0.03f, TreeDensityFar = 0.08f },
        ["pigsty"] = theme => theme with { ClearWays = true, TreeSalt = 503, TreeLineRing = 5, ThicketTiles = 5f, TreeDensityNear = 0.04f, TreeDensityFar = 0.09f },
        ["hay_meadow"] = theme => theme with { ClearWays = true, TreeSalt = 601, TreeLineRing = 7, ThicketTiles = 9f, TreeDensityNear = 0.02f, TreeDensityFar = 0.05f },
        ["forest_path"] = theme => theme with { ClearWays = true, TreeSalt = 811 },
        ["windfall"] = theme => theme with { ClearWays = true, TreeSalt = 907 },
        ["hidden_glade"] = theme => theme with { ClearWays = true, TreeSalt = 1009 },
        ["walled_garden"] = theme => theme with { ClearWays = true, TreeSalt = 709, TreeLineRing = 0, ThicketTiles = 3f, TreeDensityNear = 0.12f, TreeDensityFar = 0.16f },
    };

    /// <summary>A roofed hall by day, dust in the air and the walls cut where they would hide someone.</summary>
    public static readonly BackdropThemeDefinition Barn = new()
    {
        BiomeId = "barn",
        HasGroundPlane = true,
        Cutaway = true,
        GroundPlaneColor = new(0.045f, 0.034f, 0.024f),
        Particles = BackdropParticleKind.Motes,
        MoteColor = new(1f, 0.92f, 0.7f, 0.34f),
        MoteCount = 40,
        LitProps = true,
        Features = RoomBackdrops.Sewer,
        Skirt = RoomBackdrops.Cave.Skirt with { GroundSurface = SurfaceType.Dirt, DifficultSurface = SurfaceType.Dirt, WallSurface = SurfaceType.Wood },
    };

    public static readonly BackdropThemeDefinition Cellar = Barn with
    {
        BiomeId = "cellar",
        GroundPlaneColor = new(0.03f, 0.026f, 0.024f),
        MoteColor = new(0.9f, 0.85f, 0.7f, 0.18f),
        MoteCount = 20,
        Skirt = Barn.Skirt with { WallSurface = SurfaceType.Stone },
    };
}
