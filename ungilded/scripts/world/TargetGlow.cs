using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;

namespace Ungilded.World;

/// <summary>Puts a thin line of light round the person or thing the interact key works on, and fades it as the target changes.</summary>
public partial class TargetGlow : Node
{
    /// <summary>The material laid over a sprite.</summary>
    [Export] public ShaderMaterial SpriteLine { get; set; } = null!;

    /// <summary>The material of a model's shell: the mask, with the line as its next pass.</summary>
    [Export] public ShaderMaterial ModelMask { get; set; } = null!;

    [Export] public float FadeSeconds { get; set; } = 0.12f;

    /// <summary>The line and its dark edge where the look uses the AgX tone map, as in daylight and in the ward's streets. That map
    /// greys a bright gold, so this one has no blue. Elsewhere the materials' own colours stand.</summary>
    [Export] public Color AgxLine { get; set; } = new(1.3f, 1f, 0f, 0.95f);
    [Export] public Color AgxEdge { get; set; } = new(0.06f, 0.045f, 0.03f, 0.5f);

    private sealed class Target(Node3D over, List<LitThing> things)
    {
        public readonly Node3D Over = over;
        public readonly List<LitThing> Things = things;
        public float Shown;
    }

    private readonly List<Target> _targets = new();
    private readonly Dictionary<Mesh, ArrayMesh> _shells = new();
    private Node3D? _over;

    public override void _Ready() => RenderingServer.FramePreDraw += Refresh;

    public override void _ExitTree()
    {
        RenderingServer.FramePreDraw -= Refresh;
        foreach (var target in _targets) Release(target);
        _targets.Clear();
    }

    /// <summary>Light <paramref name="things"/>, which stand for <paramref name="over"/>, and let any other target go dark.</summary>
    public void Light(Node3D over, IReadOnlyList<GeometryInstance3D> things)
    {
        // A map that is being taken down reports its spots as left, and there is no viewport to ask by then.
        if (!IsInsideTree()) return;
        _over = over;
        if (_targets.Any(target => target.Over == over) || things.Count == 0) return;
        var lit = things.Select(Lit).OfType<LitThing>().ToList();
        if (GreysGold())
            foreach (var thing in lit) thing.Paint(AgxLine, AgxEdge);
        _targets.Add(new Target(over, lit));
    }

    public void Dim() => _over = null;

    private LitThing? Lit(GeometryInstance3D thing) => thing switch
    {
        Sprite3D sprite => new LitSprite(sprite, SpriteLine, sprite is BillboardSpriteAnimator),
        MeshInstance3D { Mesh: { } mesh } => new LitModel(thing, Shell(mesh), new[] { Transform3D.Identity }, ModelMask),
        MultiMeshInstance3D { Multimesh: { Mesh: { } mesh } many } =>
            new LitModel(thing, Shell(mesh), Enumerable.Range(0, many.InstanceCount).Select(many.GetInstanceTransform), ModelMask),
        _ => null,
    };

    private bool GreysGold() =>
        (GetViewport().GetCamera3D()?.Environment ?? GetViewport().FindWorld3D()?.Environment)?.TonemapMode == Environment.ToneMapper.Agx;

    private ArrayMesh Shell(Mesh mesh)
    {
        if (!_shells.TryGetValue(mesh, out var shell)) _shells[mesh] = shell = ShellMesh.Of(mesh);
        return shell;
    }

    public override void _Process(double delta)
    {
        for (int i = _targets.Count - 1; i >= 0; i--)
        {
            var target = _targets[i];
            float goal = target.Over == _over ? 1f : 0f;
            target.Shown = Mathf.MoveToward(target.Shown, goal, (float)delta / FadeSeconds);
            target.Things.RemoveAll(thing => !thing.Alive);
            foreach (var thing in target.Things) thing.Show(target.Shown);
            if (goal > 0f || target.Shown > 0f) continue;
            Release(target);
            _targets.RemoveAt(i);
        }
    }

    /// <summary>The light goes while a menu has the game paused, and fades in after it.</summary>
    public override void _Notification(int what)
    {
        if (what != NotificationPaused) return;
        foreach (var target in _targets)
        {
            target.Shown = 0f;
            foreach (var thing in target.Things)
                if (thing.Alive) thing.Show(0f);
        }
    }

    /// <summary>The picture of a sprite can change after every _Process, so it is read just before the frame is drawn.</summary>
    private void Refresh()
    {
        foreach (var target in _targets)
            foreach (var thing in target.Things)
                if (thing.Alive) thing.Refresh();
    }

    private static void Release(Target target)
    {
        foreach (var thing in target.Things) thing.Release();
    }
}
