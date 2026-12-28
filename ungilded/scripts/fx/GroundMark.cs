using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Grid;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Fx;

/// <summary>What an effect leaves on the squares it crossed: laid on the floor under the move and target markers, strong at first,
/// then faint, then gone.</summary>
public partial class GroundMark : Node3D
{
    /// <summary>Over the floor and under an aura's skin (AuraField.Lift).</summary>
    private const float Lift = 0.009f;
    private const float RubbleLift = 0.02f;
    private static readonly (float U, float V)[] Rising = { (0, 0), (1, 0), (1, 1), (0, 0), (1, 1), (0, 1) };
    private static readonly (float U, float V)[] Falling = { (0, 0), (1, 0), (0, 1), (1, 0), (1, 1), (0, 1) };

    [Export] public MeshInstance3D Skin { get; set; } = null!;
    [Export] public MultiMeshInstance3D Stones { get; set; } = null!;
    /// <summary>Under the move and target markers.</summary>
    private const int DryPriority = -1;
    /// <summary>Over the water's own surface.</summary>
    private const int WetPriority = 2;
    private readonly List<ShaderMaterial> _drawings = new();
    private Tween? _aging;
    private float _strength = 1;

    public GroundMarkKind Kind { get; private set; }
    public Vector2 Middle { get; private set; }
    public int Weight { get; private set; }

    public Vector2 MiddleOf(ThreeMarkLook look, Vector3 origin, Vector2 way, float reach)
        => new Vector2(origin.X, origin.Z) + (look.Shape is MarkShape.Disc or MarkShape.One ? Vector2.Zero : way * reach * 0.5f);

    private void Set(string name, Variant value)
    {
        foreach (var drawing in _drawings) drawing.SetShaderParameter(name, value);
    }

    /// <summary>Clears before its time.</summary>
    public void Leave(float seconds)
    {
        _aging?.Kill();
        Stones.Hide();
        var tween = CreateTween();
        tween.TweenMethod(Callable.From((float left) => Set("strength", left)), _strength, 0f, seconds);
        tween.TweenCallback(Callable.From(QueueFree));
    }

    /// <param name="origin">Where the effect came from, on the floor.</param>
    /// <param name="way">Its direction, for a cone or a line.</param>
    /// <param name="floors">What each square is made of (<see cref="MarkFloors"/>). Without it every square is paving.</param>
    public void Lay(ThreeMarkLook look, Vector3 origin, Vector2 way, float reach, IEnumerable<PF2eVec> tiles, Func<PF2eVec, bool> wet, TerrainHeightMap height, ulong seed, List<Vector2> landings, Texture2D? floors)
    {
        (Kind, Middle, Weight) = (look.Ground, MiddleOf(look, origin, way, reach), look.Weight);
        ArrayMesh? mesh = null;
        var cloth = (ShaderMaterial)Skin.MaterialOverride;
        Skin.MaterialOverride = null;
        foreach (var part in tiles.GroupBy(wet))
        {
            var skin = new SurfaceTool();
            skin.Begin(Mesh.PrimitiveType.Triangles);
            foreach (var tile in part)
            {
                var corners = height.Corners(tile);
                bool rising = Mathf.Abs(corners.SW - corners.NE) <= Mathf.Abs(corners.SE - corners.NW);
                foreach (var (u, v) in rising ? Rising : Falling)
                {
                    skin.SetNormal(Vector3.Up);
                    skin.SetUV(new Vector2(tile.x + u, tile.y + v));
                    skin.AddVertex(new Vector3(tile.x + u, corners.SampleSurfaceHeight(u, v) * height.HeightScale + Lift, tile.y + v));
                }
            }
            var drawing = (ShaderMaterial)cloth.Duplicate();
            drawing.RenderPriority = part.Key ? WetPriority : DryPriority;
            _drawings.Add(drawing);
            skin.SetMaterial(drawing);
            mesh = skin.Commit(mesh);
        }
        if (mesh == null) { QueueFree(); return; }
        Skin.Mesh = mesh;
        Set("kind", (int)look.Ground);
        Set("shape", look.Shape == MarkShape.One ? (int)MarkShape.Disc : (int)look.Shape);
        Set("origin", new Vector2(origin.X, origin.Z));
        // A blow throws its drops onward, and a burst throws them every way.
        if (look.Ground == GroundMarkKind.Flecks && look.Shape == MarkShape.Disc) Set("origin", new Vector2(origin.X, origin.Z) - way * reach * ThrownShare);
        Set("way", way);
        Set("reach", reach);
        Set("dark", look.GroundDark);
        Set("pale", look.GroundPale);
        Set("glow", look.GroundGlow);
        Set("opacity", look.GroundOpacity);
        bool line = look.Shape == MarkShape.Line;
        if (look.Ground is GroundMarkKind.Cracks or GroundMarkKind.Burn)
            Set("strokes", line ? MarkStrokes.Burn(reach, BurnWidth, seed)
                : look.Ground == GroundMarkKind.Burn ? MarkStrokes.Forks(reach, look.Shape == MarkShape.Cone ? ConeArms : DiscArms, seed)
                : MarkStrokes.Cracks(reach, look.Shape == MarkShape.Cone ? ConeArms : DiscArms, seed));
        if (floors != null) Set("floors", floors);
        // Cracks need the blows too: soft ground inside the mark tears open where they fell.
        if (look.Ground is GroundMarkKind.Cracks or GroundMarkKind.Broken or GroundMarkKind.Torn)
        {
            // A cone shows only a few of its stones coming down.
            if (landings.Count == 0 || look.Shape == MarkShape.Cone) landings = landings.Concat(Blows(look.Shape, new(origin.X, origin.Z), way, reach, seed)).ToList();
            var blows = landings.Take(MostBlows).ToArray();
            float wide = look.Shape == MarkShape.One ? reach : BlowMetres;
            Set("blows", blows.Select((at, index) => new Vector3(at.X, at.Y, wide * (look.Shape == MarkShape.One ? 1.25f : 0.75f + 0.5f * (index * 0.618f % 1f)))).ToArray());
            Set("blow_count", blows.Length);
        }
        Age(look);
        if (look.Rubble > 0) Scatter(look, origin, way, reach, wet, height, seed, look.Ground is GroundMarkKind.Broken or GroundMarkKind.Torn ? landings : null);
    }

    /// <summary>Metres across the picture of a lightning burn. The shader reads the same number.</summary>
    private const float BurnWidth = 2.4f;

    /// <summary>The shader reads the same number.</summary>
    private const int MostBlows = 24;
    /// <summary>The shader throws drops this share of the reach along the blow.</summary>
    private const float ThrownShare = 0.35f;
    private const float BlowMetres = 0.85f;

    /// <summary>Places a fall of stone struck, for an effect that does not show them.</summary>
    private static List<Vector2> Blows(MarkShape shape, Vector2 origin, Vector2 way, float reach, ulong seed)
    {
        if (shape == MarkShape.One) return new() { origin };
        var random = new RandomNumberGenerator { Seed = seed };
        int count = Mathf.Clamp(Mathf.RoundToInt(reach * (shape == MarkShape.Disc ? 2.6f : 1.8f)), 3, MostBlows);
        return Enumerable.Range(0, count).Select(_ => origin + shape switch
        {
            MarkShape.Disc => Vector2.FromAngle(random.RandfRange(0, Mathf.Tau)) * Mathf.Sqrt(random.Randf()) * reach * 0.85f,
            MarkShape.Cone => way.Rotated(random.RandfRange(-0.65f, 0.65f)) * Mathf.Sqrt(random.RandfRange(0.04f, 1)) * reach * 0.92f,
            _ => way * reach * random.Randf() + way.Orthogonal() * random.RandfRange(-0.3f, 0.3f),
        }).ToList();
    }

    /// <summary>A cone shows a quarter of the circle, so its circle has more arms.</summary>
    private const int DiscArms = 9, ConeArms = 11;

    private void Age(ThreeMarkLook look)
    {
        Set("strength", 1);
        void Left(float left) => Set("strength", _strength = left);
        var tween = _aging = CreateTween();
        tween.SetParallel();
        tween.TweenMethod(Callable.From((float grown) => Set("grown", grown)), 0f, 1f, Mathf.Max(0.02f, look.SweepSeconds));
        tween.TweenMethod(Callable.From((float heat) => Set("heat", heat)), 1f, 0f, look.GroundHeatSeconds).SetDelay(look.SweepSeconds);
        tween.TweenMethod(Callable.From<float>(Left), 1f, look.FaintShare, look.GroundSeconds.Y).SetDelay(look.GroundSeconds.X);
        float faint = look.GroundSeconds.X + look.GroundSeconds.Y + look.GroundSeconds.Z;
        tween.TweenMethod(Callable.From<float>(Left), look.FaintShare, 0f, 2f).SetDelay(faint);
        tween.Chain().TweenCallback(Callable.From(QueueFree));
    }

    private void Scatter(ThreeMarkLook look, Vector3 origin, Vector2 way, float reach, Func<PF2eVec, bool> wet, TerrainHeightMap height, ulong seed, List<Vector2>? landings)
    {
        var random = new RandomNumberGenerator { Seed = seed + 1 };
        var stones = (MultiMesh)Stones.Multimesh.Duplicate();
        stones.InstanceCount = look.Rubble;
        var lying = new Transform3D[look.Rubble];
        var thrown = new (Vector3 From, float Up, float At)[look.Rubble];
        for (int index = 0; index < look.Rubble; index++)
        {
            float angle = random.RandfRange(0, Mathf.Tau), far = reach * random.RandfRange(0.42f, 0.95f), size = random.RandfRange(0.07f, 0.2f);
            if (look.Shape == MarkShape.Cone) angle = way.Angle() + random.RandfRange(-0.7f, 0.7f);
            var spot = look.Shape == MarkShape.Line ? way * reach * random.Randf() + way.Orthogonal() * random.RandfRange(-0.6f, 0.6f) : Vector2.FromAngle(angle) * far;
            // Loose stone lies by the holes it came out of.
            if (landings is { Count: > 0 }) spot = landings[index % landings.Count] - new Vector2(origin.X, origin.Z) + Vector2.FromAngle(angle) * random.RandfRange(0.15f, 0.65f);
            var at = new Vector3(origin.X + spot.X, 0, origin.Z + spot.Y);
            var tile = new PF2eVec(Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Z));
            // A stone that falls in water sinks.
            if (wet(tile)) size = 0.001f;
            at.Y = height.SampleY(tile, at.X - tile.x, at.Z - tile.y) + RubbleLift + size * 0.18f;
            var turned = Basis.FromEuler(new Vector3(random.RandfRange(-0.5f, 0.5f), random.RandfRange(0, Mathf.Tau), random.RandfRange(-0.5f, 0.5f)));
            lying[index] = new Transform3D(turned.Scaled(new Vector3(size, size * 0.7f, size)), at);
            thrown[index] = (at.Lerp(origin, 0.3f), random.RandfRange(0.5f, 1.3f), look.SweepSeconds * far / reach);
        }
        Stones.Multimesh = stones;
        void Pose(float time)
        {
            for (int index = 0; index < lying.Length; index++)
            {
                float t = Mathf.Clamp((time - thrown[index].At) / 0.5f, 0, 1);
                var pose = lying[index];
                pose.Origin = thrown[index].From.Lerp(pose.Origin, t) + Vector3.Up * (4 * t * (1 - t) * thrown[index].Up);
                if (time < thrown[index].At) pose = pose.ScaledLocal(Vector3.One * 0.001f);
                else if (t < 1) pose = pose.RotatedLocal(Vector3.Right, (1 - t) * 7);
                stones.SetInstanceTransform(index, pose);
            }
        }
        void Sink(float share)
        {
            for (int index = 0; index < lying.Length; index++) stones.SetInstanceTransform(index, lying[index].Translated(Vector3.Down * share * 0.3f));
        }
        Pose(0);
        var tween = CreateTween();
        float fall = look.SweepSeconds + 0.55f;
        tween.TweenMethod(Callable.From<float>(Pose), 0f, fall, fall);
        tween.TweenInterval(Mathf.Max(0, look.GroundSeconds.X + look.GroundSeconds.Y - fall));
        tween.TweenMethod(Callable.From<float>(Sink), 0f, 1f, 1.2f);
        tween.TweenCallback(Callable.From(Stones.Hide));
    }
}
