using Godot;

namespace Ungilded.Combat;

/// <summary>The depth of a camera-facing sprite as assets/shaders/sprite_stand.gdshaderinc draws it: that of a body that stands
/// upright, while its picture leans back with the camera. The instance values reach every pass of the sprite at once.</summary>
public static class SpriteStand
{
    /// <summary>Radians between the picture and the plane of its depth, at most. A figure on a map stands upright up to this pitch.</summary>
    public const float Upright = 1f;

    /// <summary>The same on a fight's board, whose effects are placed on the picture itself.</summary>
    public const float Board = 0.4f;

    /// <summary>The floor of a thing that does not stand on one.</summary>
    public const float NoFloor = -1000f;

    private static readonly StringName LeanName = "stand_lean", PivotName = "stand_pivot", FloorName = "stand_floor", NearerName = "stand_nearer";

    public static void Set(GeometryInstance3D sprite, float lean, float pivot = 0f, float floor = NoFloor, float nearer = 0f)
    {
        sprite.SetInstanceShaderParameter(LeanName, lean);
        sprite.SetInstanceShaderParameter(PivotName, pivot);
        sprite.SetInstanceShaderParameter(FloorName, floor);
        sprite.SetInstanceShaderParameter(NearerName, nearer);
    }

    /// <summary>Move <paramref name="point"/>, on the picture of a sprite at <paramref name="anchor"/>, along the view to the depth its
    /// pixel is drawn at. <paramref name="scale"/> keeps a thing there its size on screen.</summary>
    public static Vector3 OnBody(Camera3D camera, Vector3 anchor, float lean, Vector3 point, out float scale)
    {
        scale = 1f;
        var basis = camera.GlobalBasis.Orthonormalized();
        float turn = Mathf.Clamp(Mathf.Asin(Mathf.Clamp(basis.Z.Y, -1f, 1f)), -lean, lean);
        var normal = basis.Z * Mathf.Cos(turn) - basis.Y * Mathf.Sin(turn);
        if (camera.Projection == Camera3D.ProjectionType.Orthogonal)
            return point + basis.Z * ((anchor - point).Dot(normal) / Mathf.Max(basis.Z.Dot(normal), 0.05f));
        var from = camera.GlobalPosition;
        float across = (point - from).Dot(normal);
        if (Mathf.Abs(across) < 0.01f) return point;
        scale = Mathf.Clamp((anchor - from).Dot(normal) / across, 0.5f, 1.5f);
        return from + (point - from) * scale;
    }
}
