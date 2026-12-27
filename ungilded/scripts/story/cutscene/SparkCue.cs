using Godot;

namespace Ungilded.Story.Cutscene;

/// <summary>A small burst at an actor's side on the walkable field, as when a buckle snaps.</summary>
[GlobalClass]
public partial class SparkCue : StageCue
{
    [Export] public StringName Actor { get; set; } = "";

    /// <summary>The one on whose side it shows.</summary>
    [Export] public StringName Toward { get; set; } = "";

    [Export] public PackedScene? Effect { get; set; }

    /// <summary>Metres over the floor.</summary>
    [Export] public float Height { get; set; } = 0.72f;

    /// <summary>The place in the actor's picture, from the top left, unflipped. (0, 0) uses <see cref="Toward"/> and <see cref="Height"/>.</summary>
    [Export] public Vector2I Pixel { get; set; }

    [Export] public Color Tint { get; set; } = new(1f, 0.93f, 0.72f);
    [Export] public float Size { get; set; } = 0.34f;

    public override bool Passing => true;

    public override bool PlayOnField(IFieldCast cast) => Effect != null && cast.Burst(Actor, Toward, Effect, Height, Tint, Size, Pixel == Vector2I.Zero ? null : Pixel);
}
