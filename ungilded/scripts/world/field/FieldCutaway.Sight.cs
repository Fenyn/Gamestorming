using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The cutaway of the lit room, narrowed to what the party can see (<see cref="RoomSight"/>). Walls that
/// hide only floor round a corner stand until a hero comes into line with it. The open room rule
/// (<see cref="TerrainCutaway.OpenRoom"/>) keeps the whole room in view and uses none of it.
/// </summary>
public partial class FieldCutaway
{
    /// <summary>Cut walls only for floor the party has a line of sight to. Off, the whole lit room counts.</summary>
    [Export] public bool CutOnlySeen { get; set; } = true;

    /// <summary>The part of an area a hero has to see before walls are cut for it.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float SeenShare { get; set; } = 0.5f;

    /// <summary>The part of it a hero has to keep in sight for them to stay cut.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float KeptShare { get; set; } = 0.25f;

    /// <summary>Seconds an area stays in view after the last hero lost sight of it, and seconds between two
    /// changes in one room, so no wall goes up and down while the party moves about at a corner.</summary>
    [Export] public float SeenHoldSeconds { get; set; } = 1.2f;

    private ConcurrentDictionary<string, RoomSight> _sights = new();

    /// <summary>The cuts found so far, by room and areas in view.</summary>
    private ConcurrentDictionary<(string Room, ulong View), CutawayMap> _sightCuts = new();
    private readonly HashSet<(string Room, ulong View)> _finding = new();
    private ulong _inView;
    private double _sinceCut;

    /// <summary>Per area, the seconds it has been out of sight while still in view.</summary>
    private readonly Dictionary<int, double> _lost = new();

    /// <summary>Forget the sights and cuts of the floor before.</summary>
    private void ForgetSights()
    {
        _sights = new ConcurrentDictionary<string, RoomSight>();
        _sightCuts = new ConcurrentDictionary<(string, ulong), CutawayMap>();
        _finding.Clear();
        _inView = 0;
    }

    /// <summary>Whether a tile of the stage's skirt layout stops a sight line. Reads only the plan, so any thread may ask.</summary>
    private Func<int, int, bool> SightBlocks()
    {
        int margin = Stage.Skirt?.Margin ?? 0;
        var layout = _floor.Plan.Layout;
        return (x, y) => !layout.IsInBounds(x - margin, y - margin) || layout.GetTile(x - margin, y - margin) is TileRole.Wall or TileRole.Empty;
    }

    /// <summary>Take this floor's sights and start on its cuts: each view a hero can have of a
    /// room is found in the background, so a step round a corner costs no frame.</summary>
    private void FindSightCuts(FloorCuts found)
    {
        ForgetSights();
        var (map, sights, cuts, enter, kept) = (found.Floor, _sights = found.Sights, _sightCuts, SeenShare, KeptShare);
        if (Stage.OpenRoomCut) return;
        Task.Run(() =>
        {
            var wanted = sights.SelectMany(s => s.Value.Views(enter).Union(s.Value.Views(kept)).Select(view => (Room: s.Key, View: view))).ToList();
            Parallel.ForEach(wanted, new ParallelOptions { MaxDegreeOfParallelism = 4 },
                key => cuts.TryAdd(key, map.WithFloorInView(sights[key.Room].Floor(key.View))));
        });
    }

    /// <summary>Show the cut for what the party sees now. On <paramref name="arrive"/> the room has just been
    /// lit: what a hero there would keep in sight counts at once, and a cut not found yet is found on the spot.
    /// Else the walls wait for it.</summary>
    internal void CutForSight(bool arrive, double delta = 0)
    {
        if (arrive)
        {
            _inView = 0;
            _lost.Clear();
        }
        if (!CutOnlySeen || Stage.Cutaway is not { OpenRoom: false, Map: { } map } cutaway || !_sights.TryGetValue(_floor.ActiveScreen, out var sight)) return;
        int margin = Stage.Skirt?.Margin ?? 0;
        var tiles = _party.Figures().Select(at => GridSpace.WorldToGrid(at)).Select(t => _floor.Plan.Merged(t)).Select(t => (t.x + margin, t.y + margin));
        ulong view = sight.InView(tiles, _inView, arrive ? KeptShare : SeenShare, KeptShare);
        if (view == 0) return;
        for (int area = 0; area < sight.AreaCount; area++)
        {
            ulong bit = 1ul << area;
            if ((_inView & bit) == 0 || (view & bit) != 0) _lost.Remove(area);
            else if ((_lost[area] = _lost.GetValueOrDefault(area) + delta) < SeenHoldSeconds) view |= bit;
        }
        _sinceCut += delta;
        if (!arrive && (view == _inView || _sinceCut < SeenHoldSeconds)) return;
        var key = (_floor.ActiveScreen, view);
        if (!_sightCuts.TryGetValue(key, out var cut))
        {
            if (!arrive)
            {
                if (!_finding.Add(key)) return;
                var cuts = _sightCuts;
                Task.Run(() => cuts.TryAdd(key, map.WithFloorInView(sight.Floor(view))));
                return;
            }
            cut = _sightCuts[key] = map.WithFloorInView(sight.Floor(view));
        }
        _inView = view;
        _sinceCut = 0;
        cutaway.Show(cut);
    }

    /// <summary>The cut of <paramref name="screenId"/> for a hero who has just come in on <paramref name="tile"/>.</summary>
    public CutawayMap? CutFrom(string screenId, PF2eVec tile)
    {
        if (Stage.Cutaway?.Map is not { } map || !_sights.TryGetValue(screenId, out var sight)) return null;
        int margin = Stage.Skirt?.Margin ?? 0;
        var at = _floor.Plan.Merged(_floor.Plan.Global(screenId, tile));
        ulong view = sight.InView(new[] { (at.x + margin, at.y + margin) }, 0, SeenShare, KeptShare);
        return view == 0 ? null : _sightCuts.GetOrAdd((screenId, view), _ => map.WithFloorInView(sight.Floor(view)));
    }
}
