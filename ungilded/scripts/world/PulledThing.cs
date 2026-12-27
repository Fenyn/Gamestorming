using Godot;

namespace Ungilded.World;

/// <summary>A thing someone pulls out of its place and pushes back in. <see cref="ClipThing.Clips"/> give the metres it is out along its
/// parent's Z. Below 0 it is gone, for a picture that draws it in the hand.</summary>
public partial class PulledThing : ClipThing
{
    [Export] public Node3D? Model { get; set; }

    private Vector3? _home;

    protected override void Apply(float before, float metres)
    {
        if (Model == null) return;
        _home ??= Model.Position;
        Model.Visible = metres >= 0f;
        Model.Position = _home.Value + Vector3.Back * Mathf.Max(metres, 0f);
    }
}
