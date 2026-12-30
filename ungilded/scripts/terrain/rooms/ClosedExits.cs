using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>Fills the closed exits of an open-air room with what grows or lies there. <see cref="SecretDoorway"/> fills a secret way. The pieces are in assets/rooms/closing_&lt;biome&gt;.tres, written by tools/world/room_life/closings.py: x runs along
/// the exit from its middle, z from the middle of its squares into the room.</summary>
public static class ClosedExits
{
    private const string Folder = "res://assets/rooms/closing_";
    private const int TurnSalt = 0x51C3;

    /// <summary>The pieces in every closed exit of <paramref name="layout"/>, or null when it has none. The layout is the skirt, its
    /// board <paramref name="margin"/> tiles in.</summary>
    public static Node3D? Build(string biome, MapLayout? layout, TerrainHeightMap heights, int margin)
    {
        if (layout?.RoomId == null || !ResourceLoader.Exists($"{Folder}{biome}.tres")) return null;
        var exits = Runs(layout, margin, SquareFeature.ClosedExit).ToList();
        if (exits.Count == 0) return null;
        var root = new Node3D { Name = "ClosedExits" };
        foreach (var pieces in ResourceLoader.Load<RoomDressing>($"{Folder}{biome}.tres").Pieces)
        {
            var places = exits.SelectMany(exit => Fill(pieces, exit, layout.Seed)).Select(place => place with { Origin = RoomScenery.Grounded(place.Origin, heights, margin) }).ToList();
            if (places.Count > 0) root.AddChild(pieces.Draw(places));
        }
        return root;
    }

    internal static IEnumerable<Transform3D> Fill(RoomPieces pieces, Run exit, int seed)
    {
        float side = MapHash.Hash01((int)exit.Middle.X, (int)exit.Middle.Z, seed + TurnSalt) < 0.5f ? -1f : 1f;
        var turned = new Transform3D(new Basis(Vector3.Up, Mathf.Atan2(exit.Inward.X, exit.Inward.Z)), exit.Middle);
        foreach (var place in pieces.Places)
            if (Mathf.Abs(place.Origin.X) <= exit.Length * 0.5f)
                yield return turned * (place with { Origin = place.Origin with { X = place.Origin.X * side } });
    }

    internal readonly record struct Run(Vector3 Middle, Vector3 Inward, int Length);

    /// <summary>The squares of a kind along each side of the board, as unbroken runs in board coordinates.</summary>
    internal static IEnumerable<Run> Runs(MapLayout layout, int margin, SquareFeature kind)
    {
        int width = layout.Width - 2 * margin, height = layout.Height - 2 * margin;
        var sides = new (int Length, System.Func<int, PF2eVec> Square, Vector3 Inward)[]
        {
            (height, i => new PF2eVec(0, i), Vector3.Right), (height, i => new PF2eVec(width - 1, i), Vector3.Left),
            (width, i => new PF2eVec(i, 0), Vector3.Back), (width, i => new PF2eVec(i, height - 1), Vector3.Forward),
        };
        foreach (var (length, square, inward) in sides)
            for (int from = 0, i = 0; i <= length; i++)
            {
                if (i < length && layout.Holds(square(i).x + margin, square(i).y + margin, kind)
                    && (kind == SquareFeature.SecretDoor || !layout.Holds(square(i).x + margin, square(i).y + margin, SquareFeature.SecretDoor))) continue;
                if (i > from)
                {
                    var (first, last) = (square(from), square(i - 1));
                    yield return new Run(new Vector3((first.x + last.x + 1) * 0.5f, 0f, (first.y + last.y + 1) * 0.5f), inward, i - from);
                }
                from = i + 1;
            }
    }
}
