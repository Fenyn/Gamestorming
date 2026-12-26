using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Joined pictures: one sprite of two people stands in for both of them for a while.</summary>
public partial class CutsceneSet
{
    private sealed record ShownPair(CutsceneActor Picture, List<CutsceneActor> Hidden);

    private readonly List<ShownPair> _pairs = new();

    /// <summary>Show the picture of <paramref name="cue"/> and hide its two people until its time is over.</summary>
    public async Task ShowPair(PairCue cue)
    {
        if (Cast?.HasArt(cue.Pair) != true) return;
        var picture = Actor(cue.Pair);
        var people = new[] { cue.First, cue.Second }.Select(Actor).ToList();
        // Another picture of other people stays: the Cleric holds the Mother while the Captain lifts the Player.
        foreach (var old in _pairs.Where(p => p.Picture == picture || p.Hidden.Intersect(people).Any()).ToList()) EndPair(old);
        var hidden = people.Where(a => a.Visible).ToList();
        foreach (var actor in hidden) actor.Visible = false;
        picture.Place(cue.Tile, StandPoint(cue.Tile, 1) + new Vector3(cue.Offset.X, 0f, cue.Offset.Y), cue.Facing);
        var shown = new ShownPair(picture, hidden);
        _pairs.Add(shown);
        if (cue.Seconds <= 0f) return;
        await ToSignal(GetTree().CreateTimer(cue.Seconds), SceneTreeTimer.SignalName.Timeout);
        if (IsInstanceValid(this)) EndPair(shown);
    }

    private void EndPairs()
    {
        foreach (var shown in _pairs.ToList()) EndPair(shown);
    }

    private void EndPair(ShownPair shown)
    {
        if (!_pairs.Remove(shown)) return;
        shown.Picture.Visible = false;
        foreach (var actor in shown.Hidden) actor.Visible = true;
    }
}
