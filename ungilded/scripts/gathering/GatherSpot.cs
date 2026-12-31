using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Audio;
using Ungilded.Props;

namespace Ungilded.Gathering;

public enum GatherBlow { None, WrongTool, Hit, Taken }

/// <summary>One thing on a map that gives a material: a tree, a rock, a berry bush. It needs nothing round it. Whoever works it calls
/// <see cref="Strike"/>, and whoever keeps the haul listens to <see cref="Taken"/>.</summary>
public partial class GatherSpot : Node3D
{
    [Export(PropertyHint.File, "*.json")] public string DataFile { get; set; } = "";
    [Export] public GatherLook[] Looks { get; set; } = Array.Empty<GatherLook>();
    [Export] public string Kind { get; set; } = "";
    [Export] public GatherSize Size { get; set; }

    /// <summary>The name of the spot in the save, one of its own on its map. Empty takes the node's name.</summary>
    [Export] public string Id { get; set; } = "";

    /// <summary>A locked spot is there but can't be worked. A guarded one is locked until the guards are gone.</summary>
    [Export] public bool Locked { get; set; }

    /// <summary>What it gives in place of the kind's own item and count. Empty and 0 leave them.</summary>
    [Export] public string GivesItem { get; set; } = "";
    [Export] public int GivesCount { get; set; }

    /// <summary>Metres over the spot the words stand.</summary>
    [Export] public float WordHeight { get; set; } = 1.2f;
    [Export] public float ShakeDegrees { get; set; } = 4f;
    [Export] public float ShakeSeconds { get; set; } = 0.18f;
    [Export] public float FallDegrees { get; set; } = -82f;
    [Export] public float FallSeconds { get; set; } = 0.7f;
    [Export] public float ShrinkSeconds { get; set; } = 0.14f;

    /// <summary>The last blow fell: the spot, the item and how many.</summary>
    public event Action<GatherSpot, string, int>? Taken;

    private readonly List<(CollisionObject3D Body, uint Layer)> _bodies = new();
    private CollisionShape3D[] _solids = Array.Empty<CollisionShape3D>();
    private GeometryInstance3D[]? _things;
    private Node3D? _model;
    private Transform3D _stood;
    private Tween? _tween;
    private GatherLook? _look;
    private int _struck;

    /// <summary>Where it stands, seen from above.</summary>
    public Vector2 Foot => new(GlobalPosition.X, GlobalPosition.Z);

    public string SpotId => Id.Length > 0 ? Id : Name.ToString();
    public GatherKind Data { get; private set; } = null!;
    public string Item => GivesItem.Length > 0 ? GivesItem : Data.Item;
    public int Count => GivesCount > 0 ? GivesCount : Data.Yield(Size).Count;

    /// <summary>Seconds from the last blow until the thing lies on the ground.</summary>
    public float SecondsToGround => _look?.Falls == true ? FallSeconds : 0f;

    /// <summary>Whether the thing stands on a part of the area, seen from above.</summary>
    public bool Touches(Rect2 area)
    {
        if (area.HasPoint(Foot)) return true;
        const int tries = 5;
        foreach (var solid in _solids)
        {
            var into = solid.GlobalTransform.AffineInverse();
            for (int i = 0; i < tries * tries; i++)
            {
                var at = area.Position + area.Size * new Vector2(i % tries, i / tries) / (tries - 1);
                var here = into * new Vector3(at.X, solid.GlobalPosition.Y, at.Y);
                if (solid.Shape is BoxShape3D box ? Mathf.Abs(here.X) <= box.Size.X / 2f && Mathf.Abs(here.Z) <= box.Size.Z / 2f
                    : solid.Shape is CylinderShape3D round && new Vector2(here.X, here.Z).Length() <= round.Radius) return true;
            }
        }
        return false;
    }

    /// <summary>True while the thing stands there.</summary>
    public bool IsUp { get; private set; } = true;

    /// <summary>True when a blow would do something.</summary>
    public bool IsOpen => IsUp && !Locked;

    /// <summary>What a light round the spot goes round.</summary>
    public IReadOnlyList<GeometryInstance3D> Things => _things ??= Parts<GeometryInstance3D>().Where(part => part is not SpriteBase3D).ToArray();

    /// <summary>The trees of the model, for a stage that fades trees out of the camera's way.</summary>
    public IEnumerable<TreeProp> Trees => Parts<TreeProp>();

    public override void _Ready()
    {
        Data = GatherKinds.From(DataFile).Find(Kind) ?? throw new InvalidOperationException($"[GatherSpot] {GetPath()}: no kind '{Kind}' in {DataFile}.");
        _look = Looks.FirstOrDefault(look => look.Kind == Kind);
        if (_look?.Of(Size) is not { Length: > 0 } models)
        {
            GD.PushError($"[GatherSpot] {GetPath()}: no model for '{Kind}'.");
            return;
        }
        // The same place shows the same model each time.
        var chance = new Random(Mathf.RoundToInt(GlobalPosition.X * 100f) * 7919 + Mathf.RoundToInt(GlobalPosition.Z * 100f) * 104729);
        _model = models[chance.Next(models.Length)].Instantiate<Node3D>();
        AddChild(_model);
        if (!_look.Still) _model.RotateY(chance.NextSingle() * Mathf.Tau);
        _stood = _model.Transform;
        _bodies.AddRange(Parts<CollisionObject3D>().Select(body => (body, body.CollisionLayer)));
        _solids = Parts<CollisionShape3D>().ToArray();
        if (!IsUp) SetUp(false);
    }

    /// <summary>Show the thing whole, or take it away, at once.</summary>
    public void SetUp(bool up)
    {
        _tween?.Kill();
        (IsUp, _struck) = (up, 0);
        Block(up);
        if (_model == null) return;
        _model.Transform = _stood;
        // A tree stays in the scene unseen, because the stage still counts it among those it fades.
        _model.Visible = up;
    }

    /// <summary>One blow. The last one takes the thing away and gives what it holds.</summary>
    /// <param name="tool">The tool in hand. Null uses the kind's own.</param>
    public GatherBlow Strike(string? tool = null)
    {
        if (!IsOpen) return GatherBlow.None;
        if (!Data.Works(tool ?? Data.OwnTool)) return GatherBlow.WrongTool;
        bool last = ++_struck >= Data.Yield(Size).Hits;
        string sound = last && Data.LastSound.Length > 0 ? Data.LastSound : Data.HitSound;
        if (sound.Length > 0) SoundBoard.Instance?.Play(sound);
        if (!last)
        {
            Shake();
            return GatherBlow.Hit;
        }
        IsUp = false;
        Block(false);
        Go();
        Taken?.Invoke(this, Item, Count);
        return GatherBlow.Taken;
    }

    private void Shake()
    {
        if (_model == null) return;
        Lean(0f);
        _tween = CreateTween();
        _tween.TweenMethod(Callable.From<float>(t => Lean(Mathf.Sin(t * Mathf.Tau) * (1f - t) * ShakeDegrees)), 0f, 1f, ShakeSeconds);
    }

    private void Go()
    {
        if (_model == null) return;
        Lean(0f);
        _tween = CreateTween();
        if (_look!.Falls) _tween.TweenMethod(Callable.From<float>(Lean), 0f, FallDegrees, FallSeconds).SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.In);
        else _tween.TweenProperty(_model, "scale", Vector3.One * 0.05f, ShrinkSeconds);
        _tween.TweenCallback(Callable.From(() => _model.Visible = false));
    }

    /// <summary>Stand the thing at an angle to the camera. Turning off the last tween first keeps two of them from fighting.</summary>
    private void Lean(float degrees)
    {
        if (degrees == 0f) _tween?.Kill();
        _model!.Transform = _stood with { Basis = new Basis(Vector3.Right, Mathf.DegToRad(degrees)) * _stood.Basis };
    }

    private void Block(bool on)
    {
        foreach (var (body, layer) in _bodies) body.CollisionLayer = on ? layer : 0;
    }

    private IEnumerable<T> Parts<T>() where T : Node => _model == null ? Enumerable.Empty<T>() : Under<T>(_model);

    private static IEnumerable<T> Under<T>(Node node) where T : Node
    {
        if (node is T found) yield return found;
        foreach (var child in node.GetChildren())
            foreach (var part in Under<T>(child)) yield return part;
    }
}
