using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Terrain;

namespace Ungilded.Props;

/// <summary>Drain pipes: one sludge pipe at the middle of each wall the sludge runs along, and one
/// water pipe on each long far wall over board floor, with a puddle at its foot. An authored room has its water pipes over water.</summary>
public partial class SewerDressing
{
    private IEnumerable<Func<bool>?> PlacePipes(Pass pass)
    {
        int margin = pass.Margin;
        var layout = pass.Layout;
        var faces = pass.Faces;

        if (SludgePipeScene != null)
        {
            foreach (var run in StraightRuns(faces.Where(f => layout.GetTile(f.Open.x, f.Open.y) == TileRole.DifficultTerrain)))
            {
                var face = run[run.Count / 2];
                var at = face.Foot(margin) + WallProps.Out(face) * WallInset;
                if (Crowded(at, pass.Taken)) continue;
                pass.Props.AddScene(SludgePipeScene, face, at, pass.Shade(face.OpenRing));
                pass.Props.AddStain(PipeStain, face, margin, pass.Shade(face.OpenRing));
                pass.Taken.Add(at);
                yield return null;
            }
        }

        // The two far walls are the ones the combat opening camera faces.
        if (WaterPipeScene == null) yield break;
        foreach (var normal in new[] { new Vector2I(1, 0), new Vector2I(0, 1) })
        {
            var wall = faces.Where(f => f.Normal == normal && f.OpenRing == 0).OrderBy(SewerWalls.Along).ToList();
            if (wall.Count < WaterPipeMinWall) continue;
            // In an authored room the water has to fall into water.
            var under = layout.RoomId != null ? TileRole.Water : TileRole.Ground;
            var candidates = wall.Skip(2).Take(wall.Count - 4)
                .Where(f => layout.GetTile(f.Open.x, f.Open.y) == under
                    && (!pass.Reserved.Contains(f.Open) || pass.UnderPipes.Contains(f.Open)))
                .ToList();
            if (candidates.Count == 0) continue;
            int pick = (int)(MapHash.Hash01(normal.X, normal.Y, layout.Seed + SaltPipe) * candidates.Count) % candidates.Count;
            var face = candidates[pick];
            var at = face.Foot(margin) + WallProps.Out(face) * WallInset;
            if (Crowded(at, pass.Taken)) continue;
            // No slime stain behind a water pipe: a dark patch round the outlet reads as a doorway.
            pass.Props.AddScene(WaterPipeScene, face, at, pass.Shade(face.OpenRing));
            pass.Taken.Add(at);
            if (PipePuddle != null && under == TileRole.Ground)
            {
                var spot = face.Foot(margin) + WallProps.Out(face) * SewerMarks.PuddleOut;
                FloorClutter.AddDecal(_props!, PipePuddle, spot, 0, pass.Shade(face.OpenRing), pass.Props.Painter);
                var tile = pass.Board(face.Open);
                _ledger.Add(new DressPlacement(DressKind.Puddle, tile, tile, new Vector2(spot.X, spot.Z), OutfallReason));
            }
            pass.Reserved.Add(face.Open);
        }
    }

    private bool Crowded(Vector3 at, List<Vector3> taken)
        => taken.Any(t => new Vector2(t.X - at.X, t.Z - at.Z).Length() < WallPropGap);

    /// <summary>Faces split into straight runs: same normal, same wall line, consecutive tiles.</summary>
    private static List<List<WallFace>> StraightRuns(IEnumerable<WallFace> faces)
    {
        var runs = new List<List<WallFace>>();
        foreach (var group in faces.GroupBy(f => (f.Normal, SewerWalls.Line(f))))
        {
            List<WallFace>? run = null;
            int last = int.MinValue;
            foreach (var face in group.OrderBy(SewerWalls.Along))
            {
                if (run == null || SewerWalls.Along(face) != last + 1)
                {
                    run = new List<WallFace>();
                    runs.Add(run);
                }
                run.Add(face);
                last = SewerWalls.Along(face);
            }
        }
        return runs;
    }
}
