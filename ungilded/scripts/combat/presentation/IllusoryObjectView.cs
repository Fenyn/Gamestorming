using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Spellcasting.Illusions;
using Ungilded.Terrain;

namespace Ungilded.Combat;

/// <summary>
/// Illusory objects on the board: a block on each square. The block is solid to the player's side
/// until one of its members (or the caster) sees through it, then it fades. Redraws when told.
/// </summary>
public partial class IllusoryObjectView : Node3D
{
    [Export] public float HeightMetres { get; set; } = 1.2f;
    [Export] public float TileInset { get; set; } = 0.08f;
    [Export] public Color BelievedColor { get; set; } = new(0.62f, 0.58f, 0.72f, 0.9f);
    [Export] public Color SeenThroughColor { get; set; } = new(0.7f, 0.62f, 0.95f, 0.3f);

    private BoardBlocks _blocks = null!;
    private TerrainHeightMap _height = TerrainHeightMap.Flat;

    public int BlockCount => _blocks.Count;

    public override void _Ready() => _blocks = new BoardBlocks(this);

    public void SetHeightMap(TerrainHeightMap height) => _height = height;

    public void Draw(IReadOnlyList<IllusoryObject> illusions, int playerTeam, IEnumerable<ICharacter> party)
    {
        var members = party.Where(c => c.TeamId == playerTeam).ToList();
        float side = 1f - TileInset * 2f;
        foreach (var illusion in illusions)
        {
            bool seenThrough = illusion.Caster?.TeamId == playerTeam || members.Any(illusion.HasDisbelieved);
            var color = seenThrough ? SeenThroughColor : BelievedColor;
            foreach (var tile in illusion.Tiles)
                _blocks.Place(GridSpace.GridToWorld(tile, _height), new Vector3(side, HeightMetres, side), color, glow: seenThrough);
        }
        _blocks.Finish();
    }
}
