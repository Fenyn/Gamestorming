using Ungilded.Data;
using Ungilded.Terrain;
using Godot;
using PF2e.Companions;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// The board of the running encounter: the surface every elevation-aware view reads (the terrain's
/// own height map, or one a dungeon lends), and the unit tokens standing on it.
/// </summary>
public partial class CombatBoard : Node
{
    /// <summary>The unit token (scenes/combat/unit_token.tscn); each unit is an instance whose
    /// per-unit visuals are applied by UnitVisual3D.Spawn.</summary>
    [Export] public PackedScene UnitTokenScene { get; set; } = null!;

    [Export] public Node3D UnitLayer { get; set; } = null!;

    [Export] public TerrainStage Terrain { get; set; } = null!;

    private TerrainHeightMap? _borrowedHeights;

    public UnitTokens Units { get; } = new();

    /// <summary>The surface heights of the board under the fight.</summary>
    public TerrainHeightMap Heights => _borrowedHeights ?? Terrain.HeightMap;

    /// <summary>True when a dungeon lent its height map for this fight.</summary>
    public bool Borrowed => _borrowedHeights != null;

    /// <summary>True while the camera's wall cut takes <paramref name="tile"/> down: nothing is drawn at its height.</summary>
    public bool IsCutAway(PF2e.Vector2Int tile) => !Borrowed && Terrain.Cutaway?.CutTopY(tile.x, tile.y) != null;

    /// <summary>Use <paramref name="heights"/> for this fight, or the terrain's own map (null).</summary>
    public void Borrow(TerrainHeightMap? heights) => _borrowedHeights = heights;

    /// <summary>Spawn a token for <paramref name="character"/> on its tile and register it.</summary>
    public UnitVisual3D Spawn(CombatSession session, ICharacter character, float pace)
    {
        var visual = UnitVisual3D.Spawn(UnitTokenScene, character, EnemyFolderFor(session, character), session.Letters.LetterFor(character));
        visual.Position = GridSpace.CreatureToWorld(character.GridPosition, character.TileWidth, Heights);
        UnitLayer.AddChild(visual);
        visual.FollowLiveHealth = false;
        visual.ApplyPace(pace);
        visual.PlaceOnGround(character.GridPosition, Heights);
        Units[character.UniqueId] = visual;
        return visual;
    }

    /// <summary>Heroes (PC sheets) have no CreatureStatBlock and resolve their sheet from
    /// HeroSpriteMap, so they get null. Enemies get their sprite folder by creature from
    /// EnemySpriteMap: real art or the size-matched missing-art placeholder.</summary>
    public static string? EnemyFolderFor(CombatSession session, ICharacter character) => character.CreatureStats != null
        ? EnemySpriteMap.FolderForCreature(ArtNameFor(session, character), character.CreatureStats.Size)
        : null;

    /// <summary>A creature a spell makes from code can carry any name ("Arkus's Mount"); its kind names its sprite.</summary>
    private static string ArtNameFor(CombatSession session, ICharacter character)
        => session.ArtNames.TryGetValue(character, out var art) ? art : SummonArt.KindOf(character) is { } kind && EnemySpriteMap.HasArt(kind) ? kind : session.Letters.BaseNameFor(character);
}
