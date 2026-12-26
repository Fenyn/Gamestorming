using Godot;

namespace Ungilded.Story;

/// <summary>A story thing the party carries. No inventory holds it: the party has it from the moment
/// <see cref="TakenBy"/> has played until <see cref="GoneAfter"/> has.</summary>
[GlobalClass]
public partial class KeyItem : Resource
{
    [Export] public string Name { get; set; } = "";
    [Export] public string Fact { get; set; } = "";
    [Export] public Texture2D? Picture { get; set; }

    /// <summary>The words written on it, or empty.</summary>
    [Export(PropertyHint.MultilineText)] public string Writing { get; set; } = "";

    /// <summary>The beat of the story spot, or the trigger of the one-time gate line, that gives it.
    /// Empty from the start of the run.</summary>
    [Export] public string TakenBy { get; set; } = "";

    /// <summary>What uses it up, named the same way. Empty keeps it.</summary>
    [Export] public string GoneAfter { get; set; } = "";
}
