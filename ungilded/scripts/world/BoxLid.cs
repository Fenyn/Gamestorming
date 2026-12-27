using Godot;

namespace Ungilded.World;

/// <summary>A lid whose <see cref="ClipThing.Clips"/> give the degrees it stands open. Shut, the box shows as one model.</summary>
public partial class BoxLid : ClipThing
{
    /// <summary>Shown while it is shut.</summary>
    [Export] public Node3D? Shut { get; set; }

    /// <summary>The box without its lid, and the lid, which turns about its own origin.</summary>
    [Export] public Node3D? Box { get; set; }
    [Export] public Node3D? Lid { get; set; }

    protected override void Apply(float before, float degrees)
    {
        bool open = degrees > 0f;
        if (Shut != null) Shut.Visible = !open;
        if (Box != null) Box.Visible = open;
        if (Lid == null) return;
        Lid.Visible = open;
        Lid.Rotation = new Vector3(-Mathf.DegToRad(degrees), 0f, 0f);
    }
}
