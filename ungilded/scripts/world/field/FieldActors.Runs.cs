using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;

namespace Ungilded.World;

/// <summary>Clips the people of a talk play one after another (<see cref="Story.Cutscene.RunCue"/>), and whether all of them are done.</summary>
public partial class FieldActors
{
    private sealed class ClipRun
    {
        public readonly Queue<StringName> Next = new();
        public readonly List<Action> Then = new();
        public StringName Now = "";
        public bool Loops, Stays;

        /// <summary>The pictures on which the loop makes way for <see cref="Next"/>.</summary>
        public int[] LeavesOn = [];

        public readonly List<EarlyEnd> EarlyEnds = new();
    }

    private readonly record struct EarlyEnd(StringName Clip, int[] Pictures, StringName[] Next);

    private readonly Dictionary<Node3D, ClipRun> _runs = new();

    /// <summary>Cues of <see cref="PlayAfter"/> still to come.</summary>
    private int _later;

    /// <summary>True once nobody walks, no clip that ends is under way and no cue is still to come.</summary>
    public bool Settled => _later == 0 && _pictureWaits.Count == 0 && _arrivals.Count == 0 && _runs.Values.All(run => run.Loops && run.Next.Count == 0)
        && !_people.ByReach.Values.Any(person => IsInstanceValid(person) && person.OnWay);

    public bool HoldRun(StringName id, StringName[] clips, bool stays, Action then, int[]? leavesOn = null)
    {
        var node = ActorNode(id);
        if (ActorOf(node)?.Sprite is not { } sprite) return false;
        var known = clips.Where(clip => sprite.PicturesIn(clip) > 0).ToList();
        if (known.Count == 0) return false;
        bool queued = _runs.TryGetValue(node!, out var run) && run.Next.Count > 0 && sprite.HeldPose == run.Now;
        if (!queued && leavesOn is { Length: > 0 } && sprite.PicturesIn(sprite.HeldPose) > 0 && sprite.Pictures!.GetAnimationLoop(sprite.HeldPose))
            _runs[node!] = run = new ClipRun { Now = sprite.HeldPose, Loops = true, LeavesOn = leavesOn };
        else if (run == null || run.Loops && !(queued && leavesOn is { Length: > 0 }) || sprite.HeldPose != run.Now)
        {
            FinishWalk(node);
            _runs[node!] = run = new ClipRun();
            Begin(run, known[0], sprite);
            known.RemoveAt(0);
        }
        foreach (var clip in known) run.Next.Enqueue(clip);
        if (leavesOn is { Length: > 0 }) run.LeavesOn = leavesOn;
        run.Then.Add(then);
        run.Stays = stays;
        return true;
    }

    public bool CutShort(StringName id, StringName clip, int[] pictures, StringName[] next)
    {
        if (next.Length == 0 || ActorNode(id) is not { } node || !_runs.TryGetValue(node, out var run)) return false;
        run.EarlyEnds.Add(new EarlyEnd(clip, pictures, next));
        return true;
    }

    private static void Begin(ClipRun run, StringName clip, BillboardSpriteAnimator sprite)
    {
        run.Now = clip;
        run.Loops = sprite.Pictures!.GetAnimationLoop(clip);
        sprite.HoldPose(clip, stays: true);
    }

    internal void KeepRuns()
    {
        foreach (var (node, run) in _runs.ToList())
        {
            if (!IsInstanceValid(node) || ActorOf(node)?.Sprite is not { } sprite || sprite.HeldPose != run.Now)
            {
                _runs.Remove(node);
                continue;
            }
            var early = run.EarlyEnds.FirstOrDefault(end => end.Clip == run.Now && end.Pictures.Contains(sprite.DrawnFrame));
            if (early.Next != null)
            {
                run.Next.Clear();
                foreach (var clip in early.Next.Skip(1)) run.Next.Enqueue(clip);
                Begin(run, early.Next[0], sprite);
                continue;
            }
            if (run.Loops ? run.Next.Count == 0 || !run.LeavesOn.Contains(sprite.DrawnFrame) : !sprite.ClipOver) continue;
            if (run.Next.TryDequeue(out var next))
            {
                Begin(run, next, sprite);
                continue;
            }
            _runs.Remove(node);
            if (!run.Stays) sprite.HeldPose = "";
            foreach (var then in run.Then) then();
        }
    }

    private void FinishWalk(Node3D? node)
    {
        if (node is WardPerson person) person.FinishWay();
        else FinishApproach(node);
    }
}
