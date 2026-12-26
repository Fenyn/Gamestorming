using System;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>A tool that lies on the map and is gone while the clip of its owner draws it in the hand. It looks last in each frame,
/// so no picture shows two or none.</summary>
public partial class HandTool : Node3D
{
    /// <summary>The <see cref="WardPerson.PersonId"/> of its owner.</summary>
    [Export] public StringName PersonId { get; set; } = "";

    /// <summary>The clips that draw it.</summary>
    [Export] public StringName[] HeldIn { get; set; } = Array.Empty<StringName>();

    private const int AfterEveryone = 1000;

    private WardPerson? _owner;

    public override void _Ready() => ProcessPriority = AfterEveryone;

    public override void _Process(double delta)
    {
        if (!IsInstanceValid(_owner))
            _owner = GetTree().GetNodesInGroup(WardPerson.Group).OfType<WardPerson>().FirstOrDefault(p => p.PersonId == PersonId);
        Visible = _owner?.Actor?.Sprite.DrawnClip is not { } clip || !HeldIn.Contains(clip);
    }
}
