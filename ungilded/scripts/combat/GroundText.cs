using PF2e.Grid;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>The tile readout's words for a square: what lies there and what it costs to enter.</summary>
public static class GroundText
{
    private const int DifficultCost = 2;

    public static string Name(MapLayout layout, PF2eVec at)
        => layout.Holds(at.x, at.y, SquareFeature.DeepWater) ? "Deep water"
            : layout.Holds(at.x, at.y, SquareFeature.DeepSnow) ? "Deep snow"
            : layout.Holds(at.x, at.y, SquareFeature.Web) ? "Web"
            : layout.Holds(at.x, at.y, SquareFeature.Refuse) ? "Refuse"
            : layout.GetSurface(at.x, at.y).ToString();

    /// <summary>Null for plain ground. <paramref name="asDifficult"/>: the walk shown goes up a ledge or into a gap there.</summary>
    public static string? Cost(TileData? tile, bool asDifficult) => tile switch
    {
        null => null,
        { IsBlocked: true } => "Blocked",
        { EffectiveMovementCost: DifficultCost } => "Difficult terrain",
        { EffectiveMovementCost: > DifficultCost } => "Greater difficult terrain",
        _ => asDifficult ? "Difficult terrain" : null,
    };
}
