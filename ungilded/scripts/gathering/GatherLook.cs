using System;
using Godot;

namespace Ungilded.Gathering;

/// <summary>The models of a kind of spot. A spot takes one by its place. A model scene brings its own body, if it blocks the way.</summary>
[GlobalClass]
public partial class GatherLook : Resource
{
    [Export] public string Kind { get; set; } = "";
    [Export] public PackedScene[] Small { get; set; } = Array.Empty<PackedScene>();
    [Export] public PackedScene[] Large { get; set; } = Array.Empty<PackedScene>();

    /// <summary>True for a thing that topples at the last blow, as a tree does. Others shrink away.</summary>
    [Export] public bool Falls { get; set; }

    /// <summary>It always lies the same way round, so its shape is the same each time.</summary>
    [Export] public bool Still { get; set; }

    public PackedScene[] Of(GatherSize size) => size == GatherSize.Large && Large.Length > 0 ? Large : Small;
}
