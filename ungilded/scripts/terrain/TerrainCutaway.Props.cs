using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Terrain;

/// <summary>What hangs on a wall under the open room rule: it fades out while the wall behind it is cut away where it
/// hangs, and back in when the wall stands. A shader that sets its own opacity goes at the end of the fade.</summary>
public partial class TerrainCutaway
{
    [Export] public float PropFadeSeconds { get; set; } = 0.2f;

    /// <summary>Metres a prop's look point keeps inside its wall tile, and over the stub.</summary>
    private const float InsideWall = 0.15f;

    /// <summary>How much of a wall is cut before a prop on it goes, and how little before it comes back.</summary>
    private const float PropGoes = 0.6f, PropReturns = 0.4f;

    private sealed class Fade
    {
        public Vector3[] Points = System.Array.Empty<Vector3>();
        public (GeometryInstance3D Part, float Own)[] Parts = System.Array.Empty<(GeometryInstance3D, float)>();
        public bool Gone;

        /// <summary>0 in view to 1 gone.</summary>
        public float Share;
    }

    private readonly Dictionary<Node3D, Fade> _fades = new();

    /// <summary>Show every tracked prop whole again.</summary>
    private void ForgetFades()
    {
        foreach (var (node, _, keepLights) in _tracked)
            if (IsInstanceValid(node) && _fades.TryGetValue(node, out var fade))
            {
                Draw(fade, 0f);
                if (fade.Share >= 1f) SetCut(node, keepLights, false);
            }
        _fades.Clear();
    }

    private void FadeTracked(float delta)
    {
        if (GetViewport()?.GetCamera3D() is not { } camera) return;
        var eye = camera.GlobalPosition;
        foreach (var (node, tiles, keepLights) in _tracked)
        {
            if (!IsInstanceValid(node) || !node.IsInsideTree()) continue;
            bool fresh = !_fades.TryGetValue(node, out var fade);
            fade ??= _fades[node] = Read(node, tiles);
            if (_arches.Contains(node)) continue;
            if (_overSunk.Contains(node) && !tiles.Any(t => _map!.IsSunk(t.X, t.Y))) continue;
            float cut = tiles.Select((t, i) => CutAt(t.X, t.Y, fade.Points[i], eye)).Average();
            fade.Gone = cut > (fade.Gone ? PropReturns : PropGoes);
            float to = fade.Gone ? 1f : 0f;
            if (fade.Share == to) continue;
            float was = fade.Share;
            fade.Share = fresh ? to : Mathf.MoveToward(was, to, delta / Mathf.Max(0.001f, PropFadeSeconds));
            Draw(fade, fade.Share < 1f ? fade.Share : 0f);
            if (fade.Share >= 1f != was >= 1f) SetCut(node, keepLights, fade.Share >= 1f);
        }
    }

    private static void Draw(Fade fade, float share)
    {
        foreach (var (part, own) in fade.Parts)
            if (IsInstanceValid(part)) part.Transparency = 1f - (1f - own) * (1f - share);
    }

    /// <summary>A prop's parts, and the point of each of its wall tiles the prop hangs nearest to.</summary>
    private Fade Read(Node3D node, (int X, int Y)[] tiles)
    {
        var parts = node.FindChildren("*", nameof(GeometryInstance3D), true, false).OfType<GeometryInstance3D>().ToList();
        if (node is GeometryInstance3D self) parts.Add(self);
        var solid = parts.Where(p => p is not GpuParticles3D and not CpuParticles3D).Select(p => p.GlobalTransform * p.GetAabb()).ToList();
        var middle = ToLayout(solid.Count == 0 ? node.GlobalPosition : solid.Aggregate((a, b) => a.Merge(b)).GetCenter());
        return new Fade
        {
            Parts = parts.Select(p => (p, p.Transparency)).ToArray(),
            Points = tiles.Select(t =>
            {
                float low = _map!.StubTop(t.X, t.Y) * _heightScale + InsideWall, top = _map.WallTop(t.X, t.Y) * _heightScale;
                return FromLayout(new Vector3(Mathf.Clamp(middle.X, t.X + InsideWall, t.X + 1f - InsideWall),
                    Mathf.Clamp(middle.Y, low, Mathf.Max(low, top)), Mathf.Clamp(middle.Z, t.Y + InsideWall, t.Y + 1f - InsideWall)));
            }).ToArray(),
        };
    }
}
