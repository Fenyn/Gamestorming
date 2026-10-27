using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Content;
using Ungilded.Look;
using Ungilded.Terrain;

namespace Ungilded.Props;

/// <summary>Torches mark the way: one beside each passage mouth and each culvert, and one every
/// <see cref="TorchSpacing"/> tiles along a long unbroken chamber wall. An authored halo with
/// torch marks (<see cref="SewerBoard.TorchMark"/>) gets its marked torches and no others.</summary>
public partial class SewerDressing
{
    /// <summary>Hang torches at all. Off leaves the boards to the key light and the lantern.</summary>
    [Export] public bool TorchesEnabled { get; set; } = true;

    /// <summary>Torch bracket height above the floor, metres.</summary>
    [Export] public float TorchHeight { get; set; } = 1.15f;

    /// <summary>Height of a torch standing on a cut wall's stub, metres above the stub top.</summary>
    [Export] public float StubTorchLift { get; set; } = 0.3f;

    /// <summary>Torches hang on faces looking onto floor at most this many rings out.</summary>
    [Export] public int TorchRings { get; set; } = 1;

    /// <summary>Tiles of unbroken wall along the board edge per torch, rounded to the nearest count.</summary>
    [Export] public int TorchSpacing { get; set; } = 6;

    /// <summary>A wall with no mouth needs at least this many tiles to carry a torch.</summary>
    [Export] public int TorchMinRun { get; set; } = 5;

    /// <summary>Two torches stand at least this many tiles apart, wherever they hang.</summary>
    [Export] public float TorchMinGap { get; set; } = 4f;

    /// <summary>The cutaway quadrant of the combat camera's opening view (yaw 45: the camera on the
    /// +x, +z side). A wall torch prefers a face this view shows.</summary>
    [Export(PropertyHint.Range, "0,3,1")] public int OpeningQuadrant { get; set; }

    private readonly List<string> _torchNotes = new();
    private readonly List<PlacedLight> _lights = new();

    /// <summary>Each torch's rule light and the board tile it looks onto.</summary>
    public override IReadOnlyList<PlacedLight> PlacedLights => _lights;

    /// <summary>Per mouth, where its torch went or why every jamb was refused.</summary>
    public IReadOnlyList<string> TorchNotes => _torchNotes;

    private void PlaceTorches(Pass pass, WallFace? sigil)
    {
        if (!TorchesEnabled || TorchScene == null) return;
        var marks = pass.Context.Skirt.Plan?.Marks.Where(m => m.Kind == SewerBoard.TorchMark).ToList();
        if (marks is { Count: > 0 })
        {
            foreach (var mark in marks) LightMark(pass, mark, sigil);
            return;
        }
        // Wider openings first, so a side passage beside a tunnel mouth shares the tunnel's torch.
        foreach (var mouth in Openings.Where(o => o.Mouth).OrderByDescending(o => o.Width).ThenBy(o => o.First.X).ThenBy(o => o.First.Y))
            LightMouth(pass, mouth, sigil, mouth.Kind == OpeningKind.Culvert ? "culvert" : "mouth");

        var board = pass.Context.Board;
        foreach (var run in WallRuns.Where(r => r.Length >= TorchMinRun))
        {
            if (sigil is { } s && run.Normal == s.Normal && SewerWalls.Along(s) >= run.First && SewerWalls.Along(s) <= run.Last) continue;
            int edge = run.Normal.X != 0 ? board.Height : board.Width;
            int span = Math.Min(run.Last, pass.Margin + edge - 1) - Math.Max(run.First, pass.Margin) + 1;
            int count = Math.Max(1, (int)Math.Round((float)span / TorchSpacing, MidpointRounding.AwayFromZero));
            for (int i = 0; i < count; i++)
            {
                float target = run.First + (i + 0.5f) * run.Length / count - 0.5f;
                // A face the opening view shows first; then a pier front before the back of a bay.
                var piers = run.Piers.ToHashSet();
                var order = piers.Concat(run.Bays)
                    .OrderBy(f => ShownFrom(pass, f, OpeningQuadrant) ? 0 : 1)
                    .ThenBy(f => piers.Contains(f) ? 0 : 1)
                    .ThenBy(f => Mathf.Abs(SewerWalls.Along(f) - target)).ThenBy(SewerWalls.Along);
                var refused = new SortedSet<string>();
                bool hung = false;
                foreach (var face in order)
                {
                    string? why = TryHang(pass, face, sigil, $"wall {run.Length}");
                    if (why == null) { hung = true; break; }
                    refused.Add(why);
                }
                if (!hung) _torchNotes.Add($"wall run of {run.Length} facing ({run.Normal.X}, {run.Normal.Y}): no torch, {string.Join("; ", refused)}");
            }
        }

        // A deep recess (a bay, the apse) last, so it never takes a wall's torch.
        foreach (var recess in Openings.Where(o => o.Kind == OpeningKind.Recess && o.Lit))
            LightMouth(pass, recess, sigil, "recess");
    }

    /// <summary>An authored torch: hung on a wall face beside the marked floor tile, a face the
    /// opening view shows first. The board's rule light then comes from that tile.</summary>
    private void LightMark(Pass pass, HaloMark mark, WallFace? sigil)
    {
        var tile = new PF2e.Vector2Int(mark.X + pass.Margin, mark.Y + pass.Margin);
        var refused = new List<string>();
        foreach (var face in pass.Faces.Where(f => f.Open == tile)
                     .OrderBy(f => ShownFrom(pass, f, OpeningQuadrant) ? 0 : 1).ThenBy(f => f.Normal.X).ThenBy(f => f.Normal.Y))
        {
            string? why = TryHang(pass, face, sigil, "mark", authored: true);
            if (why == null)
            {
                _torchNotes.Add($"mark at ({mark.X}, {mark.Y}): torch on wall {pass.Board(face.Wall)}");
                return;
            }
            refused.Add($"{pass.Board(face.Wall)} {why}");
        }
        string note = $"mark at ({mark.X}, {mark.Y}): no torch, " + (refused.Count == 0 ? "no wall face" : string.Join("; ", refused));
        _torchNotes.Add(note);
        GD.PushWarning($"[SewerDressing] {note}");
    }

    private void LightMouth(Pass pass, SewerOpening mouth, WallFace? sigil, string reason)
    {
        var refused = new List<string>();
        string? placed = null;
        foreach (var face in Jambs(pass, mouth, OpeningQuadrant))
        {
            string? why = TryHang(pass, face, sigil, reason);
            if (why == null) { placed = $"torch on wall {pass.Board(face.Wall)}"; break; }
            refused.Add($"{pass.Board(face.Wall)} {why}");
        }
        _torchNotes.Add($"{mouth.Kind} at {pass.Board(mouth.First)}: "
            + (placed ?? (refused.Count == 0 ? "no jamb face" : "no torch, " + string.Join("; ", refused))));
    }

    /// <summary>The chamber faces beside a mouth that may carry its torch, lower end first: the
    /// outline wall flush beside the opening, a board wall standing in that line, then the end of
    /// the wall that turns into the opening.</summary>
    private static IEnumerable<WallFace> Jambs(Pass pass, SewerOpening mouth, int opening)
    {
        var (before, after) = mouth.Flanks;
        var inward = -mouth.Out;
        foreach (var (flank, edge, toMouth) in new[] { (before, mouth.Edge(0), mouth.Along), (after, mouth.Edge(mouth.Width - 1), -mouth.Along) })
        {
            var options = new[]
            {
                pass.Faces.FirstOrDefault(f => f.Normal == inward && f.Wall.x == flank.X && f.Wall.y == flank.Y),
                pass.Faces.FirstOrDefault(f => f.Normal == inward && f.Wall.x == flank.X + inward.X && f.Wall.y == flank.Y + inward.Y),
                pass.Faces.FirstOrDefault(f => f.Normal == toMouth && f.Open.x == edge.X && f.Open.y == edge.Y),
            };
            // At one end, a face the opening view shows comes first.
            foreach (var face in options.Where(f => f != default && f.OpenRing == 0)
                         .OrderBy(f => ShownFrom(pass, f, opening) ? 0 : 1))
                yield return face;
        }
    }

    /// <summary>A camera in <paramref name="quadrant"/> looks at the face and the cutaway leaves its
    /// wall standing.</summary>
    private static bool ShownFrom(Pass pass, WallFace face, int quadrant)
    {
        // Quadrant bit 0 is a camera on the -x side, bit 1 on the -z side.
        int sx = (quadrant & 1) != 0 ? -1 : 1, sz = (quadrant & 2) != 0 ? -1 : 1;
        if (face.Normal.X * sx + face.Normal.Y * sz <= 0) return false;
        return pass.Context.Cutaway?.Map is not { } map || !map.IsCut(face.Wall.x, face.Wall.y, quadrant);
    }

    /// <summary>Hangs a torch on the face, or returns why not: the sigil's wall, a face every camera
    /// that sees it cuts away (a buttress with floor on three sides), another wall prop or grate
    /// within <see cref="WallPropGap"/>, another torch within <see cref="TorchMinGap"/>. An
    /// <paramref name="authored"/> torch keeps no gap from other torches. A procedural torch on a
    /// wall every view cuts stands on the wall's stub instead (<see cref="StubTorchLift"/>), so a
    /// board walled only by thin cut walls still gets its lights.</summary>
    private string? TryHang(Pass pass, WallFace face, WallFace? sigil, string reason, bool authored = false)
    {
        if (sigil is { } s && face.Normal == s.Normal && SewerWalls.Line(face) == SewerWalls.Line(s)) return "sigil wall";
        bool shown = Enumerable.Range(0, 4).Any(q => ShownFrom(pass, face, q));
        var map = pass.Context.Cutaway?.Map;
        if (!shown && (authored || map == null)) return "always cut away";
        var foot = face.Foot(pass.Margin);
        float lift = shown ? TorchHeight
            : Mathf.Max(0f, map!.StubTop(face.Wall.x, face.Wall.y) * pass.Context.HeightScale - face.FloorY) + StubTorchLift;
        var at = foot + Vector3.Up * lift + WallProps.Out(face) * WallInset;
        if (Crowded(at, pass.Taken)) return "beside a pipe, grate or the sigil";
        var spot = new Vector2(foot.X, foot.Z);
        if (!authored && _ledger.OfKind(DressKind.Torch).Any(t => t.At.DistanceTo(spot) < TorchMinGap)) return "near another torch";
        if (pass.Props.AddScene(TorchScene!, face, at, 1f, keepLights: true, track: shown) is { } torch)
        {
            _torches.Add(torch);
            if (torch.GetNodeOrNull<RuleLight>("%RuleLight") is { } rule)
            {
                var open = pass.Board(face.Open);
                _lights.Add(new PlacedLight(new PF2e.Vector2Int(open.X, open.Y), rule));
            }
        }
        pass.Taken.Add(at);
        _ledger.Add(new DressPlacement(DressKind.Torch, pass.Board(face.Open), pass.Board(face.Wall), spot, reason));
        return null;
    }
}
