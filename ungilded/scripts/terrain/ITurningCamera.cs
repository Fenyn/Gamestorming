namespace Ungilded.Terrain;

/// <summary>A node a camera hangs under and orbits, which eases its yaw. The cutaway draws for the end of a
/// turn from the turn's start.</summary>
public interface ITurningCamera
{
    /// <summary>Radians about the up axis the turn in flight has left, 0 when none is.</summary>
    float TurnLeft { get; }
}
