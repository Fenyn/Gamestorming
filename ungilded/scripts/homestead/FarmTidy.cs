using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Homestead;

/// <summary>A plant or a loose stone that came with the map: its model, where it stands in the farm's metres, and how to change its size. 0 takes it away.</summary>
public sealed record FarmPlant(string Model, Vector3 At, Action<float> Size);

/// <summary>Keeps the working ground calm. What can't be used goes from the open squares and gets smaller along the edges, and flowers stand
/// in a few patches of one or two colours.</summary>
[GlobalClass]
public partial class FarmTidy : Resource
{
    /// <summary>What the names of the models that may stay on open ground start with, how many of them do, and their size.</summary>
    [Export] public string[] Low { get; set; } = [];
    [Export] public float LowShare { get; set; } = 0.35f;
    [Export] public float LowSize { get; set; } = 0.6f;

    /// <summary>What the names of the models start with that go everywhere: the flowers, whose place the patches take, and old furrows, which look like tilled earth.</summary>
    [Export] public string[] Gone { get; set; } = [];

    /// <summary>The size of the rest within reach of a wall, a fence or water.</summary>
    [Export] public float EdgeSize { get; set; } = 0.75f;
    [Export] public int EdgeSquares { get; set; } = 1;

    /// <summary>The middles of the flower patches, and the models of each by turns.</summary>
    [Export] public Vector2[] Patches { get; set; } = [];
    [Export] public Mesh[] PatchFlowers { get; set; } = [];
    [Export] public int KindsInPatch { get; set; } = 2;
    [Export] public int PatchCount { get; set; } = 6;
    [Export] public float PatchReach { get; set; } = 0.8f;
    [Export] public float FlowerSize { get; set; } = 0.75f;

    public bool IsGone(string model) => Starts(Gone, model);

    /// <param name="onOpen">Whether the square is ground to work, or road.</param>
    /// <param name="atEdge">Whether something that is there for good, or water, is on the square.</param>
    public void Apply(IEnumerable<FarmPlant> plants, Func<int, int, bool> onOpen, Func<int, int, bool> atEdge)
    {
        foreach (var plant in plants)
        {
            int x = Mathf.FloorToInt(plant.At.X), y = Mathf.FloorToInt(plant.At.Z);
            if (IsGone(plant.Model)) plant.Size(0f);
            else if (!onOpen(x, y)) continue;
            else if (Near(x, y, atEdge)) plant.Size(EdgeSize);
            else plant.Size(Starts(Low, plant.Model) && Chance(plant.At) < LowShare ? LowSize : 0f);
        }
    }

    /// <summary>The flowers of the patches, in the farm's metres.</summary>
    public IEnumerable<(Mesh Mesh, Transform3D Stands)> Flowerbeds()
    {
        for (int i = 0; i < Patches.Length; i++)
        {
            var chance = new Random(i * 7919 + 3);
            int first = i * KindsInPatch % PatchFlowers.Length;
            for (int k = 0; k < PatchCount; k++)
            {
                float turn = k * 2.4f, far = PatchReach * Mathf.Sqrt((k + 0.4f) / PatchCount);
                var at = new Vector3(Patches[i].X + Mathf.Cos(turn) * far, 0f, Patches[i].Y + Mathf.Sin(turn) * far * 0.7f);
                yield return (PatchFlowers[(first + k % KindsInPatch) % PatchFlowers.Length], new Transform3D(new Basis(Vector3.Up, chance.NextSingle() * Mathf.Tau).Scaled(Vector3.One * FlowerSize), at));
            }
        }
    }

    private bool Near(int x, int y, Func<int, int, bool> atEdge)
    {
        for (int j = -EdgeSquares; j <= EdgeSquares; j++)
            for (int i = -EdgeSquares; i <= EdgeSquares; i++)
                if (atEdge(x + i, y + j)) return true;
        return false;
    }

    private static float Chance(Vector3 at) => new Random(Mathf.RoundToInt(at.X * 100f) * 7919 + Mathf.RoundToInt(at.Z * 100f) * 104729).NextSingle();

    private static bool Starts(string[] names, string model) => names.Any(name => model.StartsWith(name, StringComparison.Ordinal));
}
