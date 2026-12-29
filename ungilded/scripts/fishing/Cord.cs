using System;
using Godot;

namespace Ungilded.Fishing;

/// <summary>A thin line through points of the world, as wide on screen everywhere.</summary>
public partial class Cord : MeshInstance3D
{
    /// <summary>Pixels it is wide at its start and its end, on a screen 1080 pixels high.</summary>
    [Export] public float Width { get; set; } = 1.5f;
    [Export] public float EndWidth { get; set; } = 1.5f;

    private const float ScreenHeight = 1080f;
    private readonly ImmediateMesh _ribbon = new();

    public override void _Ready() => (Mesh, TopLevel, GlobalTransform) = (_ribbon, true, Transform3D.Identity);

    public void Clear() => _ribbon.ClearSurfaces();

    /// <summary>Draw it anew. The material comes from the scene.</summary>
    public void Draw(ReadOnlySpan<Vector3> points)
    {
        _ribbon.ClearSurfaces();
        if (points.Length < 2 || GetViewport()?.GetCamera3D() is not { } camera) return;
        float pixel = 2f * Mathf.Tan(Mathf.DegToRad(camera.Fov) / 2f) / ScreenHeight;
        _ribbon.SurfaceBegin(Mesh.PrimitiveType.TriangleStrip);
        for (int i = 0; i < points.Length; i++)
        {
            var toward = camera.GlobalPosition - points[i];
            float half = Mathf.Lerp(Width, EndWidth, i / (points.Length - 1f)) * pixel * toward.Length() / 2f;
            var along = points[Math.Min(i + 1, points.Length - 1)] - points[Math.Max(i - 1, 0)];
            var side = along.Cross(toward).Normalized() * half;
            _ribbon.SurfaceAddVertex(points[i] - side);
            _ribbon.SurfaceAddVertex(points[i] + side);
        }
        _ribbon.SurfaceEnd();
    }
}
