using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Data;
using Ungilded.Story.Cutscene;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// One creature of a story pack on the field: it stands on its authored tile, still, until its
/// story spot plays. Then it turns to the leader, shows <see cref="AlertEmote"/> and walks up to
/// <see cref="StepTiles"/> tiles toward it along open floor, stopping <see cref="KeepMetres"/> short.
/// One with a <see cref="Grate"/> stays out of sight until then and climbs out of it first.
/// It never wanders, chases or touches; the spot's own fight is the encounter it previews. The host
/// (<see cref="FieldSegment"/>) wires <see cref="ScreenId"/>, <see cref="Spot"/>,
/// <see cref="Creature"/>, <see cref="Ground"/> and <see cref="IsOpen"/>.
/// </summary>
public partial class FieldPack : Node3D
{
    [Export] public PackedScene? ActorScene { get; set; }

    /// <summary>Most tiles it steps toward the party when its spot plays.</summary>
    [Export(PropertyHint.Range, "0,4,0.25")] public float StepTiles { get; set; } = 2f;

    /// <summary>Metres from the leader it stops at, so it never steps into the party.</summary>
    [Export] public float KeepMetres { get; set; } = 2f;

    /// <summary>Metres it keeps from where the rest of its pack stops.</summary>
    [Export] public float KeepApartMetres { get; set; } = 0.9f;

    [Export] public float StepSecondsPerTile { get; set; } = 0.35f;

    /// <summary>Spacing, metres, of the steps and of the floor samples along them.</summary>
    [Export] public float StepSpacing { get; set; } = 0.25f;

    [Export] public Emote AlertEmote { get; set; } = Emote.Exclaim;

    /// <summary>Seconds the emote holds after it pops in.</summary>
    [Export] public float AlertEmoteHold { get; set; } = 1.2f;

    /// <summary>Seconds after the spot plays before the first creature shows, while the camera turns to the grates.</summary>
    [Export] public float ClimbLeadSeconds { get; set; } = 0.5f;

    /// <summary>Seconds between two creatures out of one grate, so the first is clear before the next shows.</summary>
    [Export] public float ClimbStaggerSeconds { get; set; } = 0.4f;

    [Export] public float ClimbSeconds { get; set; } = 0.25f;

    /// <summary>Metres under the floor it climbs from: its body's height, so none of it shows.</summary>
    [Export] public float ClimbDepth { get; set; } = 1f;

    /// <summary>Seconds per tile of the run from the grate to its tile.</summary>
    [Export] public float ScurrySecondsPerTile { get; set; } = 0.18f;

    /// <summary>What comes out when the creature has several grates.</summary>
    [Export] public PackedScene? GatherScene { get; set; }

    /// <summary>Rim and shadow that make it read on dark stone. Null draws the plain actor.</summary>
    [Export] public FieldCreatureLook? Look { get; set; }

    public string ScreenId { get; set; } = "";
    public string Spot { get; set; } = "";
    public string Creature { get; set; } = "";

    /// <summary>Its authored tile in global field tiles.</summary>
    public PF2eVec Home { get; set; }

    /// <summary>True for a global tile it may step onto: floor of its own screen.</summary>
    public Func<PF2eVec, bool>? IsOpen { get; set; }

    public FieldGround? Ground { get; set; }

    /// <summary>True once it has stepped out for its spot.</summary>
    public bool SteppedOut { get; private set; }

    /// <summary>The floor grates it comes out of, by their centres; empty when it waits in view.</summary>
    public IReadOnlyList<Vector3> Grates { get; set; } = Array.Empty<Vector3>();

    /// <summary>Where a creature with one grate climbs out, or null when it waits in view.</summary>
    public Vector3? Grate => Grates.Count > 0 ? Grates[0] : null;

    /// <summary>The small rats that run out of several grates and gather into this creature, or null.</summary>
    public SwarmGather? Gather { get; private set; }

    /// <summary>True while it is still under its grate, out of sight.</summary>
    public bool Hiding => Grate != null && !SteppedOut;

    /// <summary>The creature's billboard, or null before <see cref="Spawn"/>.</summary>
    public CutsceneActor? Actor => _actor;

    /// <summary>Where the creature stands now: its home until it steps out, then where the step took it.</summary>
    public Vector3 Standing => _actor?.GlobalPosition ?? GlobalPosition;

    private CutsceneActor? _actor;

    /// <summary>Stand at <paramref name="world"/> facing <paramref name="facing"/>, drawn by
    /// <paramref name="definition"/> on a <paramref name="width"/>-tile space.</summary>
    public void Spawn(Vector3 world, Vector2 facing, EnemySpriteDefinition? definition, int width)
    {
        GlobalPosition = world;
        if (ActorScene == null) return;
        _actor = CutsceneActor.Spawn(ActorScene, Creature, definition, width);
        _actor.ShadeInDark = true;
        AddChild(_actor);
        _actor.Place(Vector2I.Zero, Vector3.Zero, facing);
        Look?.Apply(_actor);
        if (Hiding) _actor.Visible = false;
        if (Grates.Count < 2 || GatherScene == null) return;
        Gather = GatherScene.Instantiate<SwarmGather>();
        AddChild(Gather);
        var origin = GlobalPosition;
        Gather.Build(Grates.Select(g => g - origin).ToList(), p => IsOpen?.Invoke(GridSpace.WorldToGrid(origin + p)) ?? true);
    }

    /// <summary>Draw the sprite at <paramref name="shade"/> of the look's tint (1 in the lit room).</summary>
    public void SetShade(float shade)
    {
        if (_actor == null) return;
        if (Look != null) Look.Shade(_actor, shade);
        else _actor.SetShade(shade);
    }

    /// <summary>Turn to <paramref name="facing"/> where it stands.</summary>
    public void Face(Vector2 facing) => _actor?.Face(facing);

    /// <summary>Turn to <paramref name="leader"/>, show the emote and step toward it. The task ends
    /// when it stands again. <paramref name="stops"/> holds where each of the
    /// pack stops: its tile until it steps.</summary>
    public Task StepOut(Vector3 leader, Dictionary<FieldPack, Vector3> stops)
    {
        SteppedOut = true;
        if (_actor == null) return Task.CompletedTask;
        var toward = new Vector2(leader.X - GlobalPosition.X, leader.Z - GlobalPosition.Z);
        _actor.Face(toward);
        _actor.ShowEmote(AlertEmote, AlertEmoteHold);
        var steps = Steps(leader);
        while (steps.Count > 0 && stops.Any(s => s.Key != this && Apart(s.Value, GlobalPosition + steps[^1].World) < KeepApartMetres)) steps.RemoveAt(steps.Count - 1);
        stops[this] = steps.Count > 0 ? GlobalPosition + steps[^1].World : GlobalPosition;
        return _actor.Walk(steps, toward, StepSecondsPerTile);
    }

    private static float Apart(Vector3 a, Vector3 b) => new Vector2(a.X - b.X, a.Z - b.Z).Length();

    /// <summary>Points every <see cref="StepSpacing"/> along the line to the leader, on the floor
    /// there, in the actor's local space: as far as <see cref="StepTiles"/>, short of
    /// <see cref="KeepMetres"/>, and no farther than open floor reaches.</summary>
    private List<ActorStep> Steps(Vector3 leader)
    {
        var steps = new List<ActorStep>();
        var here = GlobalPosition;
        var offset = new Vector2(leader.X - here.X, leader.Z - here.Z);
        float reach = Mathf.Min(StepTiles, offset.Length() - KeepMetres);
        float spacing = Mathf.Max(StepSpacing, 0.05f);
        if (reach < spacing) return steps;
        var direction = offset.Normalized();
        for (float along = spacing; along <= reach + 0.001f; along += spacing)
        {
            var point = new Vector3(here.X + direction.X * along, here.Y, here.Z + direction.Y * along);
            var tile = GridSpace.WorldToGrid(point);
            if (!(IsOpen?.Invoke(tile) ?? false)) break;
            if (Ground != null) point.Y = Ground.HeightAt(point);
            steps.Add(new ActorStep(new Vector2I(tile.x, tile.y), point - here));
        }
        return steps;
    }

    /// <summary>Climb out of the grate as number <paramref name="order"/> of those it hides and run to its tile.</summary>
    public async Task ClimbOut(int order)
    {
        SteppedOut = true;
        if (_actor is not { } actor || Grate is not { } grate) return;
        if (Gather is { } gather)
        {
            await gather.Run();
            Gather = null;
            if (!IsInsideTree()) return;
            actor.Visible = true;
            gather.QueueFree();
            return;
        }
        var from = grate - GlobalPosition;
        actor.Position = from + Vector3.Down * ClimbDepth;
        actor.Face(new Vector2(-from.X, -from.Z));
        var tween = CreateTween();
        tween.TweenInterval(ClimbLeadSeconds + order * ClimbStaggerSeconds);
        tween.TweenProperty(actor, "visible", true, 0.0);
        tween.TweenProperty(actor, "position", from, ClimbSeconds).SetEase(Tween.EaseType.Out).SetTrans(Tween.TransitionType.Quad);
        var climbed = new TaskCompletionSource();
        tween.Finished += () => climbed.TrySetResult();
        void Left() => climbed.TrySetResult();
        TreeExiting += Left;
        await climbed.Task;
        TreeExiting -= Left;
        if (!IsInsideTree()) return;
        await actor.Walk(new[] { new ActorStep(new Vector2I(Home.x, Home.y), Vector3.Zero) }, new Vector2(-from.X, -from.Z), ScurrySecondsPerTile);
    }

    /// <summary>Hold still on the frame it shows, as a fight starts.</summary>
    public void Freeze() => _actor?.Freeze(true);
}
