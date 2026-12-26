using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Terrain;

/// <summary>Something dug into solid wall (the stairwell up to the street): its tiles are drawn at heights of
/// its own whatever the cut, and the walls in front of it open for a figure close by as they do for the
/// figure. From behind it is shut: the cut has its tiles back and what is built there hides.</summary>
public partial class TerrainCutaway
{
    /// <summary>A height for a tile of an opening that stands at full height.</summary>
    public const float FullHeight = Standing;

    /// <summary>Metres from a sight point of an opening within which a figure opens the walls that hide it.</summary>
    [Export] public float OpeningReach { get; set; } = 3.5f;

    /// <summary><paramref name="Heights"/> are local metres by layout tile. <paramref name="Behind"/> is the side
    /// (x and z, one of them 0) a camera sees its back from.</summary>
    private sealed record Opening(Node3D Built, IReadOnlyDictionary<(int X, int Y), float> Heights, Vector2I Behind,
        IReadOnlyList<Marker3D> Sights);

    private readonly List<Opening> _openings = new();

    /// <summary>The tiles of the openings not seen from behind, by the height they are drawn up to.</summary>
    private readonly Dictionary<(int X, int Y), float> _dug = new();

    /// <summary>Draw the tiles of <paramref name="heights"/> at those heights round <paramref name="built"/> until
    /// <see cref="Clear"/>. The markers under it stand on its floor, where a figure would.</summary>
    public void Dig(Node3D built, IReadOnlyDictionary<(int X, int Y), float> heights, Vector2I behind)
    {
        _openings.Add(new Opening(built, heights, behind, built.GetChildren().OfType<Marker3D>().ToList()));
        if (_map == null || _view < 0) return;
        DigForView();
        if (_openRoom)
        {
            WriteTiles();
            Want();
        }
        else Reveal();
    }

    /// <summary>The camera counts as behind up to 67.5 degrees off the back's own axis.</summary>
    private void DigForView()
    {
        _dug.Clear();
        int quadrant = CutawayMap.QuadrantOf(_view), slant = _view % CutawayMap.Slants, middle = CutawayMap.Slants / 2;
        int x = (quadrant & 1) != 0 ? -1 : 1, z = (quadrant & 2) != 0 ? -1 : 1;
        foreach (var (built, heights, behind, _) in _openings)
        {
            if (!IsInstanceValid(built)) continue;
            built.Visible = !(behind.X != 0 ? behind.X == x && slant >= middle : behind.Y == z && slant <= middle);
            if (!built.Visible) continue;
            foreach (var (tile, height) in heights) _dug[tile] = height;
        }
    }

    /// <summary>The figures' feet, and the sight points of openings near one of them.</summary>
    private IEnumerable<Vector3> Seen()
        => _figures.Concat(_openings.Where(o => IsInstanceValid(o.Built) && o.Built.IsVisibleInTree()).SelectMany(o => o.Sights)
            .Select(s => s.GlobalPosition).Where(at => _figures.Any(f => f.DistanceTo(at) < OpeningReach)));
}
