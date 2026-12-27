using Godot;

namespace Ungilded.Story;

/// <summary>What the player has to do next, from the moment the story step <see cref="After"/> is done.</summary>
[GlobalClass]
public partial class StoryGoal : Resource
{
    /// <summary>Empty from the start of the run.</summary>
    [Export] public string After { get; set; } = "";

    /// <summary>Empty shows no goal.</summary>
    [Export] public string Text { get; set; } = "";
}
