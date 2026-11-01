using Godot;

namespace Ungilded.Combat.Presentation;

/// <summary>Places a contact on the camera-facing sprite plane instead of inside its world-space axis.</summary>
public static class BillboardContact
{
    public static Vector3 Position(Vector3 bodyPoint, Vector3 spriteCenter, Vector3 towardCamera, float clearance)
    {
        var normal = towardCamera.Normalized();
        return bodyPoint + normal * (clearance - (bodyPoint - spriteCenter).Dot(normal));
    }
}
