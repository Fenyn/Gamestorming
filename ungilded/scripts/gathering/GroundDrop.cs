using Godot;
using Ungilded.Terrain;

namespace Ungilded.Gathering;

/// <summary>Items of one kind on the ground: they pop up, bounce, lie, and fly to the leader. Position is the point on the floor below them.</summary>
public partial class GroundDrop : Node3D
{
    [Export] public float PopSeconds { get; set; } = 0.36f;
    [Export] public float PopMetres { get; set; } = 0.75f;
    [Export] public float BounceSeconds { get; set; } = 0.2f;
    [Export] public float BounceMetres { get; set; } = 0.14f;

    /// <summary>Metres from the floor to the middle of the picture while it lies.</summary>
    [Export] public float Lift { get; set; } = 0.2f;

    /// <summary>Metres a second it starts to fly with, and what it gains each second.</summary>
    [Export] public float FlySpeed { get; set; } = 3f;
    [Export] public float FlyGain { get; set; } = 22f;

    /// <summary>How long an item counts as lying when the map opens with it.</summary>
    private const float LaidSeconds = 10f;

    private Sprite3D _icon = null!;
    private Node3D _shadow = null!;
    private Vector3 _from, _to;
    private float _age, _speed;

    /// <summary>What it shows.</summary>
    public GroundItem Holds { get; private set; } = new();

    /// <summary>Seconds since it came to rest, less than zero before.</summary>
    public float Lain => _age - PopSeconds - BounceSeconds;

    public bool Flies { get; private set; }

    /// <summary>Set it off from one point of the floor to another. The node is in the tree by then.</summary>
    public void Launch(GroundItem holds, Texture2D? icon, Vector3 from, Vector3 to)
    {
        (Holds, _from, _to) = (holds, from, to);
        Dress(icon);
        Step(0f);
    }

    /// <summary>Put it down where it has lain for a while. The node is in the tree by then.</summary>
    public void Lay(GroundItem holds, Texture2D? icon, Vector3 at)
    {
        (Holds, _from, _to) = (holds, at, at);
        Dress(icon);
        Step(PopSeconds + BounceSeconds + LaidSeconds);
    }

    private void Dress(Texture2D? icon)
    {
        (_icon, _shadow) = (GetNode<Sprite3D>("%Icon"), GetNode<Node3D>("%Shadow"));
        PixelSprite.Configure(_icon);
        _icon.Shaded = true;
        _icon.Texture = icon;
    }

    /// <summary>One frame of the pop, the bounce and the rest.</summary>
    public void Step(float delta)
    {
        _age += delta;
        float pop = Mathf.Min(1f, _age / PopSeconds), bounce = Mathf.Clamp((_age - PopSeconds) / BounceSeconds, 0f, 1f);
        GlobalPosition = _from.Lerp(_to, pop);
        Rise(PopMetres * Arc(pop) + BounceMetres * Arc(bounce));
    }

    /// <summary>One frame of the way to the leader. True once it is there.</summary>
    public bool Fly(float delta, Vector3 to, float reach)
    {
        if (!Flies) (Flies, _speed) = (true, FlySpeed);
        _speed += FlyGain * delta;
        GlobalPosition = GlobalPosition.MoveToward(to, _speed * delta);
        Rise(Mathf.MoveToward(_icon.Position.Y - Lift, Lift, delta));
        return GlobalPosition.DistanceTo(to) <= reach;
    }

    private void Rise(float metres)
    {
        _icon.Position = Vector3.Up * (Lift + metres);
        _shadow.Scale = Vector3.One * (1f - 0.5f * Mathf.Clamp(metres / PopMetres, 0f, 1f));
    }

    private static float Arc(float share) => 4f * share * (1f - share);
}
