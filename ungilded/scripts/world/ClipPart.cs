using System;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>A model someone on the map works on, which moves with the pictures of their clip: a lever, a sheet on a line.</summary>
public partial class ClipPart : Node3D
{
    [Export] public StringName PersonId { get; set; } = "";
    [Export] public StringName Clip { get; set; } = "";

    /// <summary>Degrees it is turned about <see cref="Axis"/> in each picture of the clip. In any other clip it hangs as in the first.</summary>
    [Export] public float[] Degrees { get; set; } = Array.Empty<float>();
    [Export] public Vector3 Axis { get; set; } = Vector3.Back;

    private WardPerson? _owner;
    private Basis _rest;

    public override void _Ready()
    {
        _rest = Basis;
        Turn(0);
    }

    public override void _Process(double delta)
    {
        if (!IsInstanceValid(_owner))
            _owner = GetTree().GetNodesInGroup(WardPerson.Group).OfType<WardPerson>().FirstOrDefault(p => p.PersonId == PersonId);
        if (_owner?.Actor?.Sprite is { } sprite) Turn(sprite.DrawnClip == Clip ? sprite.DrawnFrame : 0);
    }

    private void Turn(int picture)
    {
        if (Degrees.Length > 0) Basis = _rest * new Basis(Axis, Mathf.DegToRad(Degrees[picture % Degrees.Length]));
    }
}
