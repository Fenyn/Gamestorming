using System.Threading.Tasks;
using Godot;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>Drives a <see cref="PartyWalker"/> from a spike through <see cref="PartyWalker.DebugMove"/>,
/// turned by the walker's own input axes like the walk actions, so a camera turn mid-walk meets
/// the same yaw latch a player's keys do.</summary>
public static class PartyDrive
{
    /// <summary>The walk input (x screen right, y screen down) that moves <paramref name="walker"/>
    /// along the world <paramref name="direction"/> under its current input axes.</summary>
    public static Vector2 ToInput(PartyWalker walker, Vector3 direction)
    {
        var (forward, right) = walker.InputAxes;
        return new Vector2(direction.Dot(right), -direction.Dot(forward));
    }

    /// <summary>Walk along world <paramref name="direction"/> for <paramref name="seconds"/>, then stop.</summary>
    public static async Task Walk(Node host, PartyWalker walker, Vector3 direction, float seconds)
    {
        int frames = Mathf.RoundToInt(seconds * Engine.PhysicsTicksPerSecond);
        for (int i = 0; i < frames; i++)
        {
            walker.DebugMove = ToInput(walker, direction.Normalized());
            await host.ToSignal(host.GetTree(), SceneTree.SignalName.PhysicsFrame);
        }
        walker.DebugMove = Vector2.Zero;
        await host.ToSignal(host.GetTree(), SceneTree.SignalName.PhysicsFrame);
    }

    /// <summary>Steer the walker straight to <paramref name="point"/> (world XZ). False when it does
    /// not arrive within <paramref name="seconds"/>.</summary>
    public static async Task<bool> WalkTo(Node host, PartyWalker walker, Vector2 point, float seconds)
    {
        float arrive = Mathf.Max(walker.RunSpeed, walker.WalkSpeed) / Engine.PhysicsTicksPerSecond;
        int frames = Mathf.RoundToInt(seconds * Engine.PhysicsTicksPerSecond);
        bool arrived = false;
        for (int i = 0; i < frames && !arrived; i++)
        {
            var at = walker.GlobalPosition;
            var offset = point - new Vector2(at.X, at.Z);
            arrived = offset.Length() <= arrive;
            walker.DebugMove = arrived ? Vector2.Zero : ToInput(walker, new Vector3(offset.X, 0f, offset.Y).Normalized());
            await host.ToSignal(host.GetTree(), SceneTree.SignalName.PhysicsFrame);
        }
        walker.DebugMove = Vector2.Zero;
        await host.ToSignal(host.GetTree(), SceneTree.SignalName.PhysicsFrame);
        return arrived;
    }
}
