using System.Collections.Generic;
using Godot;

namespace Ungilded.Fx;

/// <summary>Moves the start of a breath, ray or shout from the point it was built around to the mouth or hand on screen.
/// What lies on the floor stays, and so does the far end.</summary>
public partial class StockSpellFx
{
    [ExportGroup("Source")]
    /// <summary>Where the effect leaves its user, in the scene as built. Zero for an effect that has no such point.</summary>
    [Export] public Vector3 Source { get; set; }
    /// <summary>Metres from <see cref="Source"/> to the far end, which stays where it is.</summary>
    [Export] public float Reach { get; set; } = 1f;

    /// <summary>For a thing too big to leave a hand: it starts this many metres past the hand, at its built height.</summary>
    [Export] public float Clearance { get; set; }

    /// <summary>For wind lines that fan out ahead: the metres they take to open from the source to their built places. Zero leaves drawn lines as built.</summary>
    [Export] public float Gather { get; set; }

    /// <summary>The mouth or hand on screen, in the parent's space. Null keeps the built start.</summary>
    public Vector3? Origin { get; set; }

    private const float AtSourceMetres = 0.45f, AimedShare = 0.5f, LongMeshMetres = 0.9f, PlacedMetres = 0.6f;
    private const float LeastRun = 0.5f, MostRun = 1.25f;

    private Vector3 _shift;
    private readonly Dictionary<Node, List<(Animation Clip, int Track)>> _moved = new();
    private readonly HashSet<Node> _turned = new(), _scaled = new();

    private void StartAtOrigin()
    {
        if (Origin is not { } origin || Source == Vector3.Zero) return;
        _shift = Effect.Transform.AffineInverse() * (origin - Position) - Source;
        if (Clearance > 0)
        {
            _shift.Y = 0;
            _shift.Z += Clearance / Effect.Transform.Basis.Z.Length();
        }
        foreach (var path in Animations) OwnTracks(GetNode<AnimationPlayer>(path));
        ShiftChildren(Effect, Transform3D.Identity);
    }

    /// <summary>The keys of a scene are shared by all its instances, so this one takes a copy.</summary>
    private void OwnTracks(AnimationPlayer player)
    {
        var root = player.GetNode(player.RootNode);
        foreach (var name in player.GetAnimationLibraryList())
        {
            var own = (AnimationLibrary)player.GetAnimationLibrary(name).Duplicate(true);
            player.RemoveAnimationLibrary(name);
            player.AddAnimationLibrary(name, own);
            foreach (var clipName in own.GetAnimationList())
            {
                var clip = own.GetAnimation(clipName);
                for (int track = 0; track < clip.GetTrackCount(); track++)
                {
                    var path = clip.TrackGetPath(track);
                    if (root.GetNodeOrNull(new NodePath(path.GetConcatenatedNames())) is not { } node) continue;
                    string property = path.GetConcatenatedSubNames();
                    if (property == "rotation") _turned.Add(node);
                    else if (property == "scale") _scaled.Add(node);
                    else if (property == "position")
                    {
                        if (!_moved.TryGetValue(node, out var tracks)) _moved[node] = tracks = new();
                        tracks.Add((clip, track));
                    }
                }
            }
        }
    }

    /// <summary>All of the way at the source, none on the floor or at the far end.</summary>
    private Vector3 Shifted(Vector3 at)
    {
        float gone = new Vector2(at.X - Source.X, at.Z - Source.Z).Length() / Reach;
        return at + _shift * (Mathf.Clamp(at.Y / Source.Y, 0f, 1f) * (1f - Mathf.Clamp(gone, 0f, 1f)));
    }

    private void ShiftChildren(Node3D parent, Transform3D frame)
    {
        var back = frame.AffineInverse();
        foreach (var child in parent.GetChildren())
        {
            if (child is not Node3D node) continue;
            var drawn = frame * node.Transform;
            if (_moved.TryGetValue(node, out var tracks))
            {
                foreach (var (clip, track) in tracks)
                    for (int key = 0; key < clip.TrackGetKeyCount(track); key++)
                        clip.TrackSetKeyValue(track, key, back * Shifted(frame * clip.TrackGetKeyValue(track, key).AsVector3()));
                continue;
            }
            // A song that turns about the singer turns about the mouth instead.
            if (_turned.Contains(node) && node is not GeometryInstance3D) node.Position += back.Basis * _shift;
            else if (node is GpuParticles3D emitter) ShiftEmitter(emitter, frame, back, drawn);
            else if (node is MeshInstance3D { Mesh: ArrayMesh mesh } line && !_scaled.Contains(node) && DrawnInPlace(drawn, mesh.GetAabb())) line.Mesh = Bent(mesh, drawn);
            else if (node is VisualInstance3D) node.Position += back.Basis * (Shifted(drawn.Origin) - drawn.Origin);
            else ShiftChildren(node, drawn);
        }
    }

    /// <summary>True for a line whose shape holds its place in the effect. A stone or a flame has its place on the node.</summary>
    private static bool DrawnInPlace(Transform3D drawn, Aabb box) => (drawn * box.GetCenter()).DistanceTo(drawn.Origin) > PlacedMetres
        || drawn * box is var seen && Mathf.Max(seen.Size.X, seen.Size.Z) > LongMeshMetres;

    private void ShiftEmitter(GpuParticles3D emitter, Transform3D frame, Transform3D back, Transform3D drawn)
    {
        var start = drawn.Origin;
        bool aimed = false;
        if (emitter.ProcessMaterial is ParticleProcessMaterial material)
        {
            start = drawn * material.EmissionShapeOffset;
            aimed = (drawn.Basis * material.Direction).Normalized().Z > AimedShare;
        }
        if (!aimed || start.DistanceTo(Source) > AtSourceMetres)
        {
            emitter.Position += back.Basis * (Shifted(start) - start);
            return;
        }
        // The stream still ends where it was built to end.
        var built = Vector3.Back * Reach;
        var way = built - _shift;
        var turn = new Basis(new Quaternion(built.Normalized(), way.Normalized())).Scaled(Vector3.One * Mathf.Clamp(way.Length() / Reach, LeastRun, MostRun));
        emitter.Transform = back * new Transform3D(turn, start + _shift) * new Transform3D(Basis.Identity, -start) * drawn;
    }

    private Vector3 Gathered(Vector3 at)
    {
        if (Gather <= 0) return at;
        float along = Mathf.Max(at.Z - Source.Z, 0f), open = Mathf.SmoothStep(0f, 1f, Mathf.Clamp(along / Gather, 0f, 1f));
        return new Vector3(Mathf.Lerp(Source.X, at.X, open), Mathf.Lerp(Source.Y, at.Y, open), Source.Z + along);
    }

    /// <summary>A copy of a drawn line whose near end starts at the new point.</summary>
    private ArrayMesh Bent(ArrayMesh mesh, Transform3D drawn)
    {
        var bent = new ArrayMesh();
        var back = drawn.AffineInverse();
        for (int surface = 0; surface < mesh.GetSurfaceCount(); surface++)
        {
            var arrays = mesh.SurfaceGetArrays(surface);
            var points = arrays[(int)Mesh.ArrayType.Vertex].AsVector3Array();
            for (int index = 0; index < points.Length; index++) points[index] = back * Shifted(Gathered(drawn * points[index]));
            arrays[(int)Mesh.ArrayType.Vertex] = points;
            bent.AddSurfaceFromArrays(mesh.SurfaceGetPrimitiveType(surface), arrays);
            if (mesh.SurfaceGetMaterial(surface) is { } look) bent.SurfaceSetMaterial(surface, look);
        }
        return bent;
    }
}
