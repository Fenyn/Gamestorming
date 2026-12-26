using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The passages that stay under rock until a hero is in them (<see cref="PassageCover"/>). A passage is
/// the area of its room (<see cref="RoomSight"/>) that holds the named climb. The part of it that can be
/// seen from the rest of the room stays open, so its mouth shows.
/// </summary>
public partial class FieldSegment
{
    /// <summary>"screen:exit" of each climb whose passage is covered.</summary>
    [Export] public string[] CoveredClimbs { get; set; } = System.Array.Empty<string>();

    private readonly List<(PassageCover Cover, HashSet<(int X, int Y)> Area)> _covers = new();

    /// <summary>The covers of the built floor.</summary>
    public IEnumerable<PassageCover> Covers => _covers.Select(c => c.Cover);

    /// <summary>Seconds since a hero last stood in a passage.</summary>
    private double _sinceCovered;

    private void WireCovers()
    {
        FreeCovers();
        int margin = Stage.Skirt?.Margin ?? 0;
        foreach (string climb in CoveredClimbs)
        {
            var parts = climb.Split(':');
            if (!Plan.Screens.TryGetValue(parts[0], out var def) || !_sights.TryGetValue(parts[0], out var sight)) continue;
            var at = Plan.Merged(Plan.Global(parts[0], def.Exits.First(e => e.Id == parts[1]).Tile));
            if (sight.PassageOf((at.x + margin, at.y + margin), SightBlocks()) is not { } passage) continue;
            var props = (Stage.Look?.Dressing as Props.SewerDressing)?.Interactables
                .Where(p => passage.Unseen.Contains((p.Tile.X + margin, p.Tile.Y + margin))).Select(p => p.Node).ToList();
            var cover = new PassageCover { Name = $"Cover_{parts[0]}_{parts[1]}" };
            RoomLayer.AddChild(cover);
            cover.Build(Stage, Biome(), passage.Unseen, props ?? new List<Node3D>(), passage.Area);
            _covers.Add((cover, passage.Area));
        }
    }

    private void FreeCovers()
    {
        foreach (var (cover, _) in _covers)
        {
            RoomLayer.RemoveChild(cover);
            cover.QueueFree();
        }
        _covers.Clear();
    }

    /// <summary>Lift a cover the frame a hero steps into its passage. It comes back
    /// <see cref="SeenHoldSeconds"/> after the last one has left.</summary>
    private void LiftCovers(double delta)
    {
        if (_covers.Count == 0) return;
        int margin = Stage.Skirt?.Margin ?? 0;
        var heroes = Figures().Select(at => Plan.Merged(GridSpace.WorldToGrid(at))).Select(t => (t.x + margin, t.y + margin)).ToList();
        _sinceCovered += delta;
        foreach (var (cover, area) in _covers)
        {
            bool inside = heroes.Any(area.Contains);
            if (inside) _sinceCovered = 0;
            if (inside == cover.Visible && (inside || _sinceCovered >= SeenHoldSeconds)) cover.SetCovered(!inside);
        }
    }
}
