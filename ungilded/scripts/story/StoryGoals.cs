using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Story;

/// <summary>The goals of a part of the story, in story order.</summary>
[GlobalClass]
public partial class StoryGoals : Resource
{
    [Export] public Godot.Collections.Array<StoryGoal> Goals { get; set; } = new();

    /// <summary>The goal of the last step in <paramref name="done"/>, or empty. Null is a run that counts no steps.</summary>
    public string Now(IReadOnlyCollection<string>? done) =>
        done == null ? "" : Goals.LastOrDefault(goal => goal.After.Length == 0 || done.Contains(goal.After))?.Text ?? "";
}
