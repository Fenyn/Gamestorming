using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// The people a map's landmark scene places for a story beat (<see cref="FieldFigure"/>), and the light the beats leave a map in.
/// The stage's <see cref="TerrainStage.Looks"/> entry named after a screen lights that screen's floor; one named
/// "screen:beat" lights it once the spot of that beat has played.
/// </summary>
public partial class FieldPeople
{
    private readonly List<FieldFigure> _figures = new();

    internal IEnumerable<FieldFigure> LiveFigures => _figures.Where(f => IsInstanceValid(f) && !f.Gone);

    /// <summary>True for the id of a figure of the map, also of one who has gone.</summary>
    internal bool HasFigure(StringName id) => _figures.Any(f => IsInstanceValid(f) && f.ActorId == id);

    /// <summary>Before the landmarks of a new floor stand.</summary>
    internal void ForgetFigures() => _figures.Clear();

    private readonly Dictionary<string, string> _after = new();

    /// <summary>False for a spot whose beat waits for one not played yet, or has already played from another spot.</summary>
    internal bool InOrder(StorySpot spot) =>
        !_after.TryGetValue(spot.BeatId, out var first) || (BeatPlayed(spot.ScreenId, first) || State.StepCounted(first)) && !BeatPlayed(spot.ScreenId, spot.BeatId);

    internal bool BeatPlayed(string screen, string beat) =>
        _floor.Plan.Screens[screen].Spots.Any(s => s.BeatId == beat && State.PlayedSpots.Contains((screen, s.Id)));

    /// <summary>The look of the floor about to be built, or empty for its biome's own.</summary>
    internal string FloorLook()
    {
        string look = "";
        foreach (var (id, def) in _floor.Plan.Screens)
        {
            if (Stage.Looks.ContainsKey(id)) look = id;
            foreach (var spot in def.Spots)
                if (Stage.Looks.ContainsKey($"{id}:{spot.BeatId}") && BeatPlayed(id, spot.BeatId)) look = $"{id}:{spot.BeatId}";
        }
        return look;
    }

    /// <summary>Take in what a landmark scene holds besides models. Whoever has played their beat does not come back.</summary>
    internal void Adopt(string screen, FieldLandmark landmark)
    {

        foreach (var (beat, first) in landmark.After) _after[beat] = first;
        foreach (var tree in landmark.Trees) Stage.FadeWithOthers(tree);
        foreach (var figure in landmark.Figures)
        {
            if (BeatPlayed(screen, figure.Beat))
            {
                figure.QueueFree();
                continue;
            }
            figure.HeightAt = at => _floor.Ground?.HeightAt(at) ?? at.Y;
            _figures.Add(figure);
        }
    }

    internal FieldFigure? FigureOf(StringName id) => LiveFigures.FirstOrDefault(f => f.ActorId == id);

    public bool Leave(StringName id, float seconds)
    {
        var all = LiveFigures.Where(f => f.ActorId == id).ToList();
        foreach (var figure in all) figure.Leave(seconds);
        return all.Count > 0;
    }

    /// <summary>A start past <paramref name="beats"/>: their people are gone, and the map is in the light they left.</summary>
    public void LeaveBeatsBehind(IReadOnlySet<string> beats)
    {
        Drop(figure => beats.Contains(figure.Beat));
        foreach (var (id, def) in _floor.Plan.Screens)
            foreach (var spot in def.Spots)
                if (beats.Contains(spot.BeatId)) Light($"{id}:{spot.BeatId}", 0f);
    }

    /// <summary>Take away whoever has played their beat, from a floor that was kept while the beat ran elsewhere.</summary>
    internal void DropPlayedFigures() => Drop(figure => _floor.Screens.Keys.Any(id => BeatPlayed(id, figure.Beat)));

    private void Drop(Func<FieldFigure, bool> which)
    {
        foreach (var figure in _figures.Where(f => IsInstanceValid(f) && which(f)).ToList())
        {
            _figures.Remove(figure);
            figure.QueueFree();
        }
    }

    public bool Light(string look, float seconds) => Stage.BlendLook(look, seconds);
}
