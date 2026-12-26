using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>Lines clicked on before their staging is over. Whoever is still on the way hurries to the end of it and only then
/// takes up what the next line asks, so nobody ends up beside the mark or turned the wrong way.</summary>
public partial class CutsceneSet
{
    private readonly record struct DelayedCue(StageCue Cue, double Due);

    /// <summary>Delayed cues not yet played. The next line plays them in the order of their times, so a line skipped
    /// early still leaves the stage as authored.</summary>
    private readonly List<DelayedCue> _delayed = new();

    /// <summary>For each actor behind the lines: what it still has to finish.</summary>
    private readonly Dictionary<StringName, Task> _late = new();

    /// <summary>Play the cues after a scene's last line, once everybody in them stands where the lines left them.</summary>
    public async Task PlayEnd(IReadOnlyCollection<StageCue> cues)
    {
        LeaveLine();
        var people = cues.SelectMany(c => c.People).Distinct().ToList();
        Hurry(people);
        await Task.WhenAll(Unfinished(people));
        if (IsInstanceValid(this) && IsInsideTree()) await Play(cues);
    }

    private void LeaveLine()
    {
        _linesPlayed++;
        EndPairs();
        foreach (var actor in _actors.Values.Where(a => a.IsWalking && Unfinished([a.Name]).Count == 0)) _late[actor.Name] = actor.WalkOver;
        var pending = _delayed.OrderBy(d => d.Due).Select(d => d.Cue).ToList();
        _delayed.Clear();
        foreach (var cue in pending.Where(c => !c.Passing)) _ = PlayBehind(cue, true);
    }

    private async Task PlayLater(StageCue cue)
    {
        var waiting = new DelayedCue(cue, Time.GetTicksMsec() / 1000.0 + cue.Delay / Engine.TimeScale);
        _delayed.Add(waiting);
        await ToSignal(GetTree().CreateTimer(cue.Delay), SceneTreeTimer.SignalName.Timeout);
        if (_delayed.Remove(waiting) && IsInsideTree()) await PlayInTurn(cue);
    }

    /// <summary>Play <paramref name="cue"/> now, or once its people are done with what an earlier line left them.</summary>
    private Task PlayInTurn(StageCue cue) => Unfinished(cue.People).Count == 0 ? cue.Play(this) : PlayBehind(cue, false);

    private async Task PlayBehind(StageCue cue, bool skipped)
    {
        int line = _linesPlayed;
        var before = Unfinished(cue.People);
        var over = new TaskCompletionSource();
        foreach (var who in cue.People) _late[who] = over.Task;
        Hurry(cue.People);
        await Task.WhenAll(before);
        if (!IsInstanceValid(this) || !IsInsideTree() || (cue.Passing && line != _linesPlayed))
        {
            over.TrySetResult();
            return;
        }
        var playing = cue.Play(this);
        if (skipped || line != _linesPlayed)
        {
            Hurry(cue.People);
            await playing;
        }
        over.TrySetResult();
        await playing;
    }

    private List<Task> Unfinished(IEnumerable<StringName> people) =>
        people.Select(p => _late.GetValueOrDefault(p)).OfType<Task>().Where(t => !t.IsCompleted).Distinct().ToList();

    private void Hurry(IEnumerable<StringName> people)
    {
        foreach (var who in people)
            if (_actors.TryGetValue(who, out var actor)) actor.Hurry();
    }
}
