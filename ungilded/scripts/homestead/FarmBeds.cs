using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.Homestead;

/// <summary>The earth of a tilled square, with two ridges along X. A bed runs on into the tilled squares beside it. A shape is made once for each set of neighbours.</summary>
[GlobalClass]
public partial class FarmBeds : Resource
{
    [Export] public Material Dry { get; set; } = null!;
    [Export] public Material Wet { get; set; } = null!;

    /// <summary>Metres: how high a ridge is, how far the bed stays inside an open side, the round of its corners and the width of its bank.</summary>
    [Export] public float Ridge { get; set; } = 0.115f;
    [Export] public float Inset { get; set; } = 0.03f;
    [Export] public float Round { get; set; } = 0.22f;
    [Export] public float Bank { get; set; } = 0.14f;

    /// <summary>The line between two joined squares: metres to each side of the border, and the share of the ridge it takes.</summary>
    [Export] public float Seam { get; set; } = 0.05f;
    [Export] public float SeamDepth { get; set; } = 0.55f;

    /// <summary>The height of the furrow in the middle of a square, as a share of the ridge. The one between two squares lies at 0.</summary>
    [Export] public float Furrow { get; set; } = 0.4f;
    [Export] public int Cells { get; set; } = 16;

    /// <summary>The neighbours from the north-west round by the east, one bit each.</summary>
    public static readonly (int X, int Y)[] Round8 = [(-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)];

    private const float Sunk = 0.04f;
    private readonly Dictionary<int, ArrayMesh> _made = new();

    public Mesh Of(Func<int, int, bool> tilled, int x, int y)
    {
        int near = 0;
        for (int i = 0; i < Round8.Length; i++)
            if (tilled(x + Round8[i].X, y + Round8[i].Y)) near |= 1 << i;
        return _made.TryGetValue(near, out var mesh) ? mesh : _made[near] = Make(near);
    }

    private ArrayMesh Make(int near)
    {
        var tool = new SurfaceTool();
        tool.Begin(Mesh.PrimitiveType.Triangles);
        for (int j = 0; j <= Cells; j++)
            for (int i = 0; i <= Cells; i++)
            {
                var at = new Vector2((float)i / Cells, (float)j / Cells);
                var (high, tone) = Height(at, near);
                const float Step = 0.02f;
                float slopeX = Height(at + new Vector2(Step, 0f), near).High - Height(at - new Vector2(Step, 0f), near).High;
                float slopeZ = Height(at + new Vector2(0f, Step), near).High - Height(at - new Vector2(0f, Step), near).High;
                tool.SetColor(new Color(tone, 0f, 0f));
                tool.SetNormal(new Vector3(-slopeX, Step * 2f, -slopeZ).Normalized());
                tool.AddVertex(new Vector3(at.X - 0.5f, high, at.Y - 0.5f));
            }
        for (int j = 0; j < Cells; j++)
            for (int i = 0; i < Cells; i++)
            {
                int a = j * (Cells + 1) + i, b = a + 1, c = a + Cells + 1, d = c + 1;
                foreach (int corner in new[] { a, b, d, a, d, c }) tool.AddIndex(corner);
            }
        return tool.Commit();
    }

    /// <summary>The height over the ground and the share of the way from the furrow to the top.</summary>
    private (float High, float Tone) Height(Vector2 at, int near)
    {
        float ridge = Mathf.Pow(Mathf.Abs(Mathf.Sin(Mathf.Tau * at.Y)), 0.8f);
        if (at.Y is > 0.25f and < 0.75f) ridge = Mathf.Lerp(Furrow, 1f, ridge);
        ridge *= 1f - SeamDepth * (1f - Mathf.SmoothStep(0f, Seam, Mathf.Min(at.X, 1f - at.X)));
        float bank = Mathf.SmoothStep(0f, Bank, Inside(at, near) - Inset);
        return (Mathf.Lerp(-Sunk, 0.02f + Ridge * ridge, bank), ridge * bank);
    }

    /// <summary>Metres to the nearest edge of the bed.</summary>
    private float Inside(Vector2 at, int near)
    {
        bool Has(int i) => (near & 1 << i) != 0;
        float far = 1f;
        float[] sides = [at.Y, 1f - at.X, 1f - at.Y, at.X];
        for (int side = 0; side < 4; side++)
            if (!Has(side * 2 + 1)) far = Mathf.Min(far, sides[side]);
        Vector2[] corners = [Vector2.Zero, Vector2.Right, Vector2.One, Vector2.Down];
        for (int i = 0; i < 4; i++)
        {
            bool before = Has((i * 2 + 7) % 8), after = Has(i * 2 + 1);
            if (before && after && !Has(i * 2)) far = Mathf.Min(far, at.DistanceTo(corners[i]));
            if (before || after) continue;
            var middle = corners[i] + (new Vector2(0.5f, 0.5f) - corners[i]) * 2f * (Round + Inset);
            var past = (at - middle) * (corners[i] * 2f - Vector2.One);
            if (past is { X: > 0f, Y: > 0f }) far = Mathf.Min(far, Round + Inset - past.Length());
        }
        return far;
    }
}
