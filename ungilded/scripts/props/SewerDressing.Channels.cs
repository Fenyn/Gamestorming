using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Terrain;

namespace Ungilded.Props;

/// <summary>Where a field's channels meet its masonry and its walkways: a culvert mouth across each
/// wide channel that runs into a wall, and an iron grating on each crossing. Set on the field look
/// only, so a battle board keeps its wall grates and stone bridges.</summary>
public partial class SewerDressing
{
    /// <summary>Headwall over a channel's end. Origin on the wall face at the walkway's level, front toward −Z.</summary>
    [Export] public PackedScene? CulvertMouthScene { get; set; }

    /// <summary>Tiles across a channel's end that <see cref="CulvertMouthScene"/> spans. A narrower end keeps its
    /// wall grate.</summary>
    [Export] public int CulvertMouthWidth { get; set; } = 3;

    /// <summary>One tile of open walkway over water. Origin at the deck, the water at ±X.</summary>
    [Export] public PackedScene? CrossingGrateModel { get; set; }

    /// <summary>Wall tiles behind a culvert mouth, in skirt coordinates: they take no wall grate.</summary>
    private readonly HashSet<Vector2I> _mouthWalls = new();

    private IEnumerable<Func<bool>?> PlaceChannels(Pass pass)
    {
        _mouthWalls.Clear();
        if (!pass.Context.Field) yield break;
        PlaceCulvertMouths(pass);
        yield return null;
        PlaceCrossings(pass);
        yield return null;
    }

    private void PlaceCulvertMouths(Pass pass)
    {
        if (CulvertMouthScene == null) return;
        var ends = SewerSites.ChannelEnds(pass.Context.Skirt, r => r == TileRole.Wall).ToHashSet();
        foreach (var (water, step) in ends)
        {
            var along = new Vector2I(Mathf.Abs(step.Y), Mathf.Abs(step.X));
            if (ends.Contains((water - along, step))) continue;
            var run = Enumerable.Range(0, CulvertMouthWidth).Select(i => water + along * i).ToList();
            if (!run.All(t => ends.Contains((t, step))) || ends.Contains((run[^1] + along, step))) continue;
            var middle = run[CulvertMouthWidth / 2];
            var bank = new[] { water - along, run[^1] + along }.Where(t => SewerSites.Role(pass.Layout, t) == TileRole.Ground).ToList();
            var face = pass.Faces.FirstOrDefault(f => f.Wall.x == middle.X + step.X && f.Wall.y == middle.Y + step.Y
                && f.Open.x == middle.X && f.Open.y == middle.Y);
            if (bank.Count == 0 || face == default || CulvertMouthScene.Instantiate() is not Node3D mouth) continue;

            mouth.Name = $"CulvertMouth_{water.X}_{water.Y}";
            var foot = face.Foot(pass.Margin) with { Y = bank.Max(pass.FloorY) };
            mouth.Transform = new Transform3D(Basis.LookingAt(WallProps.Out(face), Vector3.Up), foot);
            _props!.AddChild(mouth);
            _painter?.PaintModel(mouth);
            var walls = run.Select(t => t + step).ToList();
            pass.Context.Cutaway?.Track(mouth, walls.Select(w => (w.X, w.Y)));
            _mouthWalls.UnionWith(walls);
        }
    }

    private void PlaceCrossings(Pass pass)
    {
        if (CrossingGrateModel == null) return;
        var layout = pass.Layout;
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                var tile = new Vector2I(x, y);
                if (!LayoutQueries.IsWaterCrossing(layout, x, y)) continue;
                bool alongZ = SewerSites.Role(layout, tile + Vector2I.Right) == TileRole.Water
                    || SewerSites.Role(layout, tile + Vector2I.Left) == TileRole.Water;
                var at = new Vector3(x - pass.Margin + 0.5f, pass.FloorY(tile), y - pass.Margin + 0.5f);
                AddModel(_props!, CrossingGrateModel, new Transform3D(new Basis(Vector3.Up, alongZ ? 0f : Mathf.Pi * 0.5f), at));
            }
    }
}
