using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using Godot;

namespace Ungilded.Homestead;

/// <summary>The colors and small pictures of the large map, as assets/homestead/map_marks.json holds them. A picture is rows of palette
/// letters, and a dot is clear.</summary>
/// <param name="Projects">The picture of each building.</param>
/// <param name="Things">The picture of each thing the player puts on the farm.</param>
/// <param name="Kinds">The picture of each kind of growth or rock that shuts a road.</param>
/// <param name="Fallen">A felled giant over a road.</param>
/// <param name="Crossings">Where a road stops at water until a building of this id stands.</param>
public sealed record MapMarks(IReadOnlyDictionary<string, string> Palette, IReadOnlyDictionary<string, string> Projects, IReadOnlyDictionary<string, string> Things,
    IReadOnlyDictionary<string, string> Kinds, string Fallen, IReadOnlyDictionary<string, string> Crossings, IReadOnlyDictionary<string, string[]> Marks)
{
    public static MapMarks Parse(string json) => JsonSerializer.Deserialize<MapMarks>(json, new JsonSerializerOptions { PropertyNameCaseInsensitive = true })!;

    public Dictionary<char, Color> Colors() => Palette.ToDictionary(pair => pair.Key[0], pair => new Color(pair.Value));

    public Vector2I SizeOf(string mark) => new(Marks[mark][0].Length, Marks[mark].Length);
}
