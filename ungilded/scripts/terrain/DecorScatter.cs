using System.Collections.Generic;
using Godot;

namespace Ungilded.Terrain;

/// <summary>The node <see cref="TileDecor"/> builds: its sprites, kept so a room can recolour them.</summary>
[Tool]
public partial class DecorScatter : Node3D
{
    public List<Sprite3D> Sprites { get; } = new();

    /// <summary>The same scatter as 3D models, where <see cref="Props.SceneryCatalog"/> has them.</summary>
    public List<MultiMeshInstance3D> Models { get; } = new();

    /// <summary>Every sprite takes <paramref name="tint"/> (white when unset) scaled by
    /// <paramref name="light"/>, at full alpha. Rooms that fade with the fog of war drive it with
    /// their brightness.</summary>
    public void Shade(float light, Color? tint = null)
    {
        var color = (tint ?? Colors.White) * light;
        color.A = 1f;
        foreach (var sprite in Sprites) sprite.Modulate = color;
        foreach (var patch in Models) patch.SetInstanceShaderParameter("room_light", light);
    }
}
