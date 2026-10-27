using Godot;
using PF2e.MapGen;
using Ungilded.Terrain;

namespace Ungilded.Look;

/// <summary>What a dressing needs from a finished terrain build. <see cref="Skirt"/> is the board
/// plus its halo; <see cref="SkirtHeights"/> reads in skirt tile coordinates. <see cref="Cutaway"/>
/// hides a wall prop while its wall is cut (track it by its skirt tile), or is null when the biome
/// cuts nothing.</summary>
public sealed record DressingContext(
    MapLayout Board, SkirtResult Skirt, TerrainHeightMap SkirtHeights, float HeightScale,
    TerrainCutaway? Cutaway = null);

/// <summary>
/// Props and effects a look places on each board it lights (wall torches, drips, wall fixtures).
/// A child of the look scene, so a biome's dressing travels with its lighting and goes away with
/// it. <see cref="TerrainStage"/> calls <see cref="Dress"/> after every terrain build and
/// <see cref="Clear"/> before the next.
/// </summary>
public abstract partial class LookDressing : Node3D
{
    /// <summary>Place this board's props. <paramref name="haloShade"/> is the look's brightness
    /// for scenery a number of metres outside the board.</summary>
    public abstract void Dress(DressingContext context, System.Func<float, float> haloShade);

    /// <summary>Remove every prop the last <see cref="Dress"/> placed.</summary>
    public abstract void Clear();

    /// <summary>The lights the last <see cref="Dress"/> placed, each with the board tile it lights
    /// from. The combat rules take the board's light levels from these.</summary>
    public virtual System.Collections.Generic.IReadOnlyList<PlacedLight> PlacedLights => System.Array.Empty<PlacedLight>();
}

/// <summary>A light a dressing placed: the board tile (board coordinates; a halo tile may lie
/// outside the board) it sheds light from, and its rule radii.</summary>
public readonly record struct PlacedLight(PF2e.Vector2Int Tile, Ungilded.Props.RuleLight Light);
