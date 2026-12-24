using System.Collections.Generic;
using Godot;
using PF2e.MapGen;
using Ungilded.Look;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Props;

/// <summary>A faint mist rising off the board's channels and off its sludge, in its own colour
/// over each (cool over water, a fainter murk over sludge). The tiles of each kind are cut into
/// rectangles, one emitter each with its count scaled to its area, so no mist rises over the
/// ground or the gaps between rooms of a field segment.</summary>
public static class ChannelMist
{
    /// <summary>Mist puffs per tile of channel or sludge.</summary>
    private const float PuffsPerTile = 0.6f;

    /// <summary>Fewest puffs an emitter has.</summary>
    private const int MinPuffs = 4;

    /// <summary>Metres above the surface the emitter sits.</summary>
    private const float Lift = 0.1f;

    public static void Place(Node3D parent, DressingContext context, PackedScene scene, Color water, Color sludge)
    {
        foreach (var role in new[] { TileRole.Water, TileRole.DifficultTerrain })
        {
            int index = 0;
            foreach (var rect in Rects(context.Board, role))
            {
                if (scene.Instantiate() is not GpuParticles3D mist) return;
                int m = context.Skirt.Margin;
                float floor = context.SkirtHeights.CenterY(new PF2eVec(rect.Position.X + m, rect.Position.Y + m));
                mist.Name = $"ChannelMist_{role}_{index++}";
                mist.Position = new Vector3(rect.Position.X + rect.Size.X * 0.5f, floor + Lift, rect.Position.Y + rect.Size.Y * 0.5f);
                mist.Amount = Mathf.Max(MinPuffs, Mathf.RoundToInt(rect.Area * PuffsPerTile));
                // Disposed here: left to the finalizer thread, a particle material freed while the engine
                // still has it queued for a shader update crashes the main thread.
                using var process = mist.ProcessMaterial as ParticleProcessMaterial;
                if (process != null)
                {
                    process.EmissionBoxExtents = new Vector3(rect.Size.X * 0.5f, process.EmissionBoxExtents.Y, rect.Size.Y * 0.5f);
                    process.Color = role == TileRole.Water ? water : sludge;
                }
                parent.AddChild(mist);
            }
        }
    }

    /// <summary>The board's <paramref name="role"/> tiles as rectangles: runs along each row, a run
    /// joined to the one above when they span the same columns.</summary>
    private static List<Rect2I> Rects(MapLayout board, TileRole role)
    {
        var done = new List<Rect2I>();
        var open = new Dictionary<(int, int), Rect2I>();
        for (int y = 0; y < board.Height; y++)
        {
            var next = new Dictionary<(int, int), Rect2I>();
            int x = 0;
            while (x < board.Width)
            {
                if (board.GetTile(x, y) != role) { x++; continue; }
                int start = x;
                while (x < board.Width && board.GetTile(x, y) == role) x++;
                var span = (start, x);
                next[span] = open.Remove(span, out var above)
                    ? above with { Size = above.Size + new Vector2I(0, 1) }
                    : new Rect2I(start, y, x - start, 1);
            }
            done.AddRange(open.Values);
            open = next;
        }
        done.AddRange(open.Values);
        return done;
    }
}
