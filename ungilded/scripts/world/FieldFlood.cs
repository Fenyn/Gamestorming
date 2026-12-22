using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.World;

/// <summary>
/// A sheet of standing water over a set of floor-grid tiles, in the terrain's own water material, so
/// it joins the channel beside it. <see cref="Fill"/> raises it and <see cref="Drain"/> lowers it. Over the tiles named as
/// walkable it is a body the party cannot enter, with a reach along its edge that tells the host when
/// the leader walks into the water (<see cref="Bumped"/>).
/// </summary>
public partial class FieldFlood : Node3D
{
    /// <summary>Metres the body stands above the surface. The walker's capsule rides 0.3 m up, so the
    /// body reaches its straight side.</summary>
    [Export] public float BodyTop { get; set; } = 1f;

    /// <summary>Metres the reach stands above the surface: over a walker's foot at the waterline and
    /// under one on the rim, half a metre up.</summary>
    [Export] public float ReachTop { get; set; } = 0.6f;

    /// <summary>Metres the reach stands out past the water's edge. More than the walker's radius.</summary>
    [Export] public float Reach { get; set; } = 0.35f;

    /// <summary>Share of a drain or a fill the sheet spends fading.</summary>
    [Export] public float FadeShare { get; set; } = 0.45f;

    /// <summary>The body whose touch counts. Null means none does.</summary>
    public Node3D? Leader { get; set; }

    /// <summary>The leader walked into the water.</summary>
    public event Action<FieldFlood>? Bumped;

    private static readonly StringName ColorUniform = "water_color";

    private MeshInstance3D Sheet => GetNode<MeshInstance3D>("%Sheet");

    public override void _Ready() => GetNode<Area3D>("%Bump").BodyEntered += body =>
    {
        if (Leader != null && body == Leader) Bumped?.Invoke(this);
    };

    /// <summary>Build the sheet. <paramref name="tiles"/> are the north-west corners of its tiles and
    /// <paramref name="blocked"/> those the party could walk on, in world XZ; the node's own Y is the
    /// surface.</summary>
    public void Build(IEnumerable<Vector2I> tiles, IEnumerable<Vector2I> blocked, Material water)
    {
        var tool = new SurfaceTool();
        tool.Begin(Mesh.PrimitiveType.Triangles);
        foreach (var t in tiles)
            Quad(tool, Vector3.Up, new(t.X, 0, t.Y), new(t.X + 1, 0, t.Y), new(t.X + 1, 0, t.Y + 1), new(t.X, 0, t.Y + 1));
        Sheet.Mesh = tool.Commit();
        Sheet.MaterialOverride = water;

        foreach (var t in blocked)
        {
            GetNode("%Body").AddChild(Box(t, BodyTop, 0f));
            GetNode("%Bump").AddChild(Box(t, ReachTop, Reach));
        }
    }

    /// <summary>Let the party in and drop the surface to world height <paramref name="y"/>. The sheet
    /// fades over the last <see cref="FadeShare"/> of the way and is then freed.</summary>
    public void Drain(float y, float seconds)
    {
        GetNode<StaticBody3D>("%Body").CollisionLayer = 0;
        Leader = null;
        var tween = Move(y, seconds);
        Fade(tween, 1f, 0f, seconds).SetDelay(seconds * (1f - FadeShare));
        tween.TweenCallback(Callable.From(QueueFree));
    }

    /// <summary>Raise the surface to world height <paramref name="y"/>, fading in over the water it
    /// starts on.</summary>
    public void Fill(float y, float seconds) => Fade(Move(y, seconds), 0f, 1f, seconds);

    /// <summary>Fade the sheet between two shares of the water's own alpha, beside the last step of
    /// <paramref name="tween"/>. It takes its own copy of the material the channels share.</summary>
    private MethodTweener Fade(Tween tween, float from, float to, float seconds)
    {
        var water = (ShaderMaterial)Sheet.MaterialOverride.Duplicate();
        Sheet.MaterialOverride = water;
        var full = water.GetShaderParameter(ColorUniform).AsColor();
        void Show(float share) => water.SetShaderParameter(ColorUniform, full with { A = full.A * share });
        Show(from);
        return tween.Parallel().TweenMethod(Callable.From<float>(Show), from, to, seconds * FadeShare);
    }

    private Tween Move(float y, float seconds)
    {
        var tween = CreateTween();
        tween.TweenProperty(this, "position:y", y, seconds).SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
        return tween;
    }

    /// <summary>A box over a tile from the surface up to <paramref name="top"/>, wider by
    /// <paramref name="reach"/> on every side.</summary>
    private static CollisionShape3D Box(Vector2I tile, float top, float reach) => new()
    {
        Position = new Vector3(tile.X + 0.5f, top / 2f, tile.Y + 0.5f),
        Shape = new BoxShape3D { Size = new Vector3(1f + reach * 2f, top, 1f + reach * 2f) },
    };

    /// <summary>Two triangles, clockwise from above. White vertices let the water shader's wave move them.</summary>
    private static void Quad(SurfaceTool tool, Vector3 normal, Vector3 a, Vector3 b, Vector3 c, Vector3 d)
    {
        foreach (var v in new[] { a, b, c, a, c, d })
        {
            tool.SetColor(Colors.White);
            tool.SetNormal(normal);
            tool.AddVertex(v);
        }
    }
}
