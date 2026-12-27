using Godot;

namespace Ungilded.World;

/// <summary>A thing someone takes and puts back. In <see cref="ClipThing.Clips"/> 1 is a picture that draws it in the hand, and it is gone from its place.</summary>
public partial class TakenThing : ClipThing
{
    [Export] public Node3D? Model { get; set; }

    protected override void Apply(float before, float taken)
    {
        if (Model != null) Model.Visible = taken == 0f;
    }
}
