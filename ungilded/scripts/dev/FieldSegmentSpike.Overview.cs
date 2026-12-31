using System.Threading.Tasks;
using Godot;
using Ungilded.Terrain;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>The dev overview of the whole segment: an orthographic camera over the segment's
/// centre, fog off and every room lit for this shot only.</summary>
public partial class FieldSegmentSpike
{
    /// <summary>The orthographic view's height as a multiple of the segment's longest side.</summary>
    [Export] public float OverviewScale { get; set; } = 1.1f;

    [Export] public float OverviewYaw { get; set; } = 45f;

    [Export] public float OverviewPitch { get; set; } = 50f;

    /// <summary>Metres from the segment's centre to the orthographic camera, clear of every wall.</summary>
    [Export] public float OverviewDistance { get; set; } = 120f;

    /// <summary>Save the overview. With <paramref name="lightAll"/> false the active room stays the
    /// only lit one, to show the dim on the others.</summary>
    private async Task OverviewShot(FieldSegment field, string file, bool lightAll = true)
    {
        var layout = field.Floor.Plan.Layout;
        var centre = GridSpace.BoardCenter(layout.Width, layout.Height, field.Stage.HeightMap) + field.Stage.Position;
        var camera = new Camera3D
        {
            Projection = Camera3D.ProjectionType.Orthogonal,
            Size = OverviewScale * Mathf.Max(layout.Width, layout.Height),
            Far = OverviewDistance * 2f,
            Attributes = new CameraAttributesPractical(),
        };
        AddChild(camera);
        float yaw = Mathf.DegToRad(OverviewYaw), pitch = Mathf.DegToRad(OverviewPitch);
        float flat = OverviewDistance * Mathf.Cos(pitch);
        camera.Position = centre + new Vector3(flat * Mathf.Sin(yaw), OverviewDistance * Mathf.Sin(pitch), flat * Mathf.Cos(yaw));
        camera.LookAt(centre, Vector3.Up);
        camera.MakeCurrent();

        var environment = field.Stage.Look?.Environment.Environment;
        bool fog = environment?.FogEnabled ?? false;
        bool volumetric = environment?.VolumetricFogEnabled ?? false;
        if (environment != null)
        {
            environment.FogEnabled = false;
            environment.VolumetricFogEnabled = false;
        }
        if (lightAll) field.LightAll();

        await Shot(file);

        if (environment != null)
        {
            environment.FogEnabled = fog;
            environment.VolumetricFogEnabled = volumetric;
        }
        field.SetActiveRoom(field.Floor.ActiveScreen, false);
        field.Camera.Camera.MakeCurrent();
        RemoveChild(camera);
        camera.QueueFree();
    }
}
