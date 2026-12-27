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
public partial class FieldSegment
{
    private readonly List<FieldFigure> _figures = new();

    private IEnumerable<FieldFigure> LiveFigures => _figures.Where(f => IsInstanceValid(f) && !f.Gone);

    private readonly Dictionary<string, string> _after = new();

    /// <summary>False for a spot whose beat waits for one not played yet, or has already played from another spot.</summary>
    private bool InOrder(StorySpot spot) =>
        !_after.TryGetValue(spot.BeatId, out var first) || (BeatPlayed(spot.ScreenId, first) || State.StepCounted(first)) && !BeatPlayed(spot.ScreenId, spot.BeatId);

    private bool BeatPlayed(string screen, string beat) =>
        Plan.Screens[screen].Spots.Any(s => s.BeatId == beat && State.PlayedSpots.Contains((screen, s.Id)));

    /// <summary>The look of the floor about to be built, or empty for its biome's own.</summary>
    private string FloorLook()
    {
        string look = "";
        foreach (var (id, def) in Plan.Screens)
        {
            if (Stage.Looks.ContainsKey(id)) look = id;
            foreach (var spot in def.Spots)
                if (Stage.Looks.ContainsKey($"{id}:{spot.BeatId}") && BeatPlayed(id, spot.BeatId)) look = $"{id}:{spot.BeatId}";
        }
        return look;
    }

    /// <summary>Take in what a landmark scene holds besides models. Whoever has played their beat does not come back.</summary>
    private void Adopt(string screen, FieldLandmark landmark)
    {
        _stands.AddRange(landmark.Stands);
        _scenes.AddRange(landmark.Scenes);
        foreach (var (beat, first) in landmark.After) _after[beat] = first;
        foreach (var tree in landmark.Trees) Stage.FadeWithOthers(tree);
        foreach (var figure in landmark.Figures)
        {
            if (BeatPlayed(screen, figure.Beat))
            {
                figure.QueueFree();
                continue;
            }
            figure.HeightAt = at => Ground?.HeightAt(at) ?? at.Y;
            _figures.Add(figure);
        }
    }

    /// <summary>Everyone the dialogue camera has to take in: those of the beat now playing who are there or on their way in.</summary>
    private List<Vector3> FiguresInFrame() => LiveFigures
        .Where(f => f.InFrame && f.Present && _screens.Keys.Any(id => BeatPlayed(id, f.Beat)))
        .Select(f => f.GlobalPosition + f.FrameOffset).Concat(TalkerInFrame()).ToList();

    private FieldFigure? FigureOf(StringName id) => LiveFigures.FirstOrDefault(f => f.ActorId == id);

    public bool Enter(StringName id, float seconds)
    {
        var all = LiveFigures.Where(f => f.ActorId == id).ToList();
        foreach (var figure in all) figure.Enter(seconds);
        // The view widens to whoever comes in.
        if (_scene == null && !_talkView && Camera.DialogueFramed && all.Any(f => f.InFrame)) Camera.FrameDialogue(Figures().Concat(FiguresInFrame()).ToList());
        return all.Count > 0;
    }

    public bool Leave(StringName id, float seconds)
    {
        var all = LiveFigures.Where(f => f.ActorId == id).ToList();
        foreach (var figure in all) figure.Leave(seconds);
        return all.Count > 0;
    }

    /// <summary>A start past <paramref name="beats"/>: their people are gone, and the map is in the light they left.</summary>
    public void LeaveBeatsBehind(IReadOnlySet<string> beats)
    {
        foreach (var figure in _figures.Where(f => IsInstanceValid(f) && beats.Contains(f.Beat)).ToList())
        {
            _figures.Remove(figure);
            figure.QueueFree();
        }
        foreach (var (id, def) in Plan.Screens)
            foreach (var spot in def.Spots)
                if (beats.Contains(spot.BeatId)) Light($"{id}:{spot.BeatId}", 0f);
    }

    public bool Light(string look, float seconds) => Stage.BlendLook(look, seconds);
}
