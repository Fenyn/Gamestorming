using Godot;

namespace Ungilded.Terrain;

/// <summary>A light of a <see cref="RoomDressing"/>. Looks only: the rules do not read it.</summary>
[GlobalClass]
public partial class RoomLamp : Resource
{
    [Export] public Vector3 Place { get; set; }
    [Export] public Vector3 MirroredPlace { get; set; }
    [Export] public Color Color { get; set; } = Colors.White;
    [Export] public float Energy { get; set; } = 1f;
    [Export] public float Range { get; set; } = 5f;
}
