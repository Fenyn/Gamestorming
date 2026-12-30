using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Freeplay;

/// <summary>The floor map in a corner of the screen: bottom right while the party walks, as on the story's maps, and top left in a fight,
/// over the timeline and under the fight's own panels. The host calls <see cref="Track"/> each frame.</summary>
public partial class DungeonCornerMap : Node
{
    [Export] public float FadeSeconds { get; set; } = 0.15f;
    [Export(PropertyHint.Range, "0,1,0.01")] public float Opacity { get; set; } = 0.88f;

    private DungeonMap _walk = null!, _fight = null!;
    private int _drawn;

    public override void _Ready()
    {
        (_walk, _fight) = (GetNode<DungeonMap>("%Walk"), GetNode<DungeonMap>("%Fight"));
        foreach (var map in new[] { _walk, _fight })
        {
            map.Modulate = Colors.Transparent;
            map.Hide();
        }
    }

    public void Track(DungeonRun? run, Func<DungeonRooms> rooms, Func<int, IReadOnlyList<string>> harvest, bool walks, bool fights, double delta)
    {
        if (run != null && (walks || fights) && Known(run) is var known && known != _drawn)
        {
            _drawn = known;
            var made = rooms();
            _walk.Show(run, made, harvest);
            _fight.Show(run, made, harvest);
        }
        Fade(_walk, run != null && walks, delta);
        Fade(_fight, run != null && fights, delta);
    }

    /// <summary>Changes whenever the map would.</summary>
    private static int Known(DungeonRun run)
    {
        var hash = new HashCode();
        hash.Add(run);
        hash.Add(run.Floor);
        hash.Add(run.Room);
        hash.Add(run.Found.Count);
        hash.Add(run.Charted.Count);
        hash.Add(run.Opened.Count);
        hash.Add(run.Marked.Count);
        for (int room = 0; room < run.CurrentFloor.Rooms.Length; room++)
        {
            var state = run.State(run.Floor, room);
            hash.Add(HashCode.Combine(state.Seen, state.Cleared, state.Looted, state.Foes.Count, state.Finds?.Count(find => find.Done) ?? 0));
        }
        return hash.ToHashCode();
    }

    private void Fade(DungeonMap map, bool shown, double delta)
    {
        float alpha = Mathf.MoveToward(map.Modulate.A, shown ? Opacity : 0f, (float)delta * Opacity / FadeSeconds);
        map.Modulate = new Color(1f, 1f, 1f, alpha);
        map.Visible = alpha > 0f;
    }
}
