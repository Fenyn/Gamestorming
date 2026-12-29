using System.Collections.Generic;
using Godot;

namespace Ungilded.Fishing;

/// <summary>Where a thing is in each drawn picture, such as the rod's tip or the hand: for a clip with its side, as "fish_wait_side", a pixel x, y from the top
/// left for each picture.</summary>
public sealed class PicturePoints
{
    private readonly IReadOnlyDictionary<string, int[][]> _points;

    public PicturePoints(string file) => _points = FileAccess.FileExists(file)
        ? FishingData.Read<Dictionary<string, int[][]>>(FileAccess.GetFileAsString(file)) : new Dictionary<string, int[][]>();

    public Vector2I? In(string clip, int picture)
        => _points.TryGetValue(clip, out var points) && picture < points.Length ? new(points[picture][0], points[picture][1]) : null;
}
