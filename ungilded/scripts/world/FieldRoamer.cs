using System;
using Godot;
using Ungilded.Data;
using Ungilded.Story.Cutscene;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// A visible creature on a field screen that starts a fight on contact, the way Tales of Symphonia
/// field enemies do. It rests and wanders within <see cref="Range"/> tiles of <see cref="Home"/>,
/// on floor its screen owns; a party leader within <see cref="NoticeMetres"/> with a clear line
/// stops it for <see cref="AlertSeconds"/>, turned to the leader under <see cref="AlertEmote"/>, and
/// then draws it into a chase; its body touching the leader's raises <see cref="Touched"/> once. The
/// host wires <see cref="ScreenId"/>, <see cref="Id"/>, <see cref="Table"/>, <see cref="IsOpen"/>,
/// <see cref="Ground"/> and <see cref="Leader"/>, freezes it with the party and startles it after a
/// fight so the party has time to step away. The behaviour is in FieldRoamer.Wander.cs, and that of one that warns or
/// sleeps (<see cref="Temper"/>) in FieldRoamer.Temper.cs, and that of one that hangs from a branch in FieldRoamer.Roost.cs.
/// </summary>
public partial class FieldRoamer : Area3D
{
    [Export] public PackedScene? ActorScene { get; set; }

    /// <summary>Metres per second while wandering.</summary>
    [Export] public float WanderSpeed { get; set; } = 1.2f;

    /// <summary>Metres per second while chasing; under the party's run speed, so a party that runs gets away.</summary>
    [Export] public float ChaseSpeed { get; set; } = 3f;

    /// <summary>Distance, metres, within which a leader in sight starts a chase.</summary>
    [Export] public float NoticeMetres { get; set; } = 4f;

    /// <summary>Distance, metres, past which a chase ends.</summary>
    [Export] public float LoseMetres { get; set; } = 7f;

    /// <summary>Distance, metres, within which one that warns stops and faces a leader in sight, and past which, with
    /// <see cref="CalmMetres"/> more, it calms down.</summary>
    [Export] public float WarnMetres { get; set; } = 6f;
    [Export] public float CalmMetres { get; set; } = 1f;

    /// <summary>Distance, metres, within which one that warns charges.</summary>
    [Export] public float ChargeMetres { get; set; } = 3f;

    /// <summary>Distance, metres, within which a sleeper wakes, seen or not.</summary>
    [Export] public float WakeMetres { get; set; } = 3.3f;

    /// <summary>Seconds between two of its warnings.</summary>
    [Export] public float WarnEverySeconds { get; set; } = 2.6f;

    [Export] public Emote WarnEmote { get; set; } = Emote.Anger;

    /// <summary>Mean seconds it rests between two wanders; each rest is half to one and a half of it.</summary>
    [Export] public float RestSeconds { get; set; } = 1.8f;

    /// <summary>Seconds after a startle in which it neither notices nor touches the party.</summary>
    [Export] public float StartleSeconds { get; set; } = 2.5f;

    /// <summary>Spacing, metres, of the floor samples on a line it means to walk.</summary>
    [Export] public float LineStep { get; set; } = 0.25f;

    /// <summary>Metres per second at which the sprite's walk clip keeps pace with the ground.</summary>
    [Export] public float ClipSpeed { get; set; } = 2f;

    /// <summary>Seconds it stands still, turned to the leader under its emote, before a chase.</summary>
    [Export] public float AlertSeconds { get; set; } = 0.4f;

    [Export] public Emote AlertEmote { get; set; } = Emote.Exclaim;

    /// <summary>Seconds the alert emote holds after it pops in.</summary>
    [Export] public float AlertEmoteHold { get; set; } = 0.6f;

    /// <summary>Rim and shadow that make it read on dark stone. Null draws the plain actor.</summary>
    [Export] public FieldCreatureLook? Look { get; set; }

    public string ScreenId { get; set; } = "";
    public string Id { get; set; } = "";
    public string Table { get; set; } = "";
    public int Range { get; set; } = 3;

    /// <summary>Whether it hunts, warns or sleeps.</summary>
    public Ungilded.Content.RoamerTemper Temper { get; set; } = Ungilded.Content.RoamerTemper.Hunter;

    /// <summary>The pack it rolled at spawn from its stable seed: the fight a touch starts, and the
    /// group whose strongest creature it shows.</summary>
    public Ungilded.Content.FieldEncounter? Fight { get; set; }

    /// <summary>The creature id its sprite shows.</summary>
    public string FaceCreature { get; set; } = "";

    /// <summary>Home tile in global field tiles.</summary>
    public PF2eVec Home { get; set; }

    /// <summary>True for a global tile it may stand on and see across: floor of its own screen, off
    /// the screen's exits, landing tiles and spots.</summary>
    public Func<PF2eVec, bool>? IsOpen { get; set; }

    public FieldGround? Ground { get; set; }

    /// <summary>The body it chases and touches. Null means none.</summary>
    public Node3D? Leader { get; set; }

    /// <summary>Fires once when its body overlaps the leader's and it is neither frozen nor startled.</summary>
    public event Action<FieldRoamer>? Touched;

    /// <summary>Fires as it spots the leader, once per chase, before the alert pause.</summary>
    public event Action<FieldRoamer>? Alerted;

    /// <summary>Chases it has started, each with one alert.</summary>
    public int Alerts { get; private set; }

    /// <summary>True during the pause between spotting the leader and the chase.</summary>
    public bool Alerting => _state == State.Alert;

    /// <summary>The creature's billboard, or null before <see cref="Spawn"/>.</summary>
    public CutsceneActor? Actor => _actor;

    /// <summary>While true it stands still and touches nothing.</summary>
    public bool Frozen
    {
        get => _frozen;
        set
        {
            _frozen = value;
            if (value) SetMoving(false);
        }
    }

    /// <summary>True while it runs at the leader.</summary>
    public bool Chasing => _state == State.Chase;

    /// <summary>Seconds of startle left.</summary>
    public float StartleLeft => _startle;

    /// <summary>True once <see cref="Touched"/> fired and the host has not startled it since.</summary>
    public bool HasTouched => _touched;

    private CutsceneActor? _actor;
    private bool _frozen;
    private bool _touched;
    private float _startle;
    private Random _rng = new();

    /// <summary>Stand at <paramref name="world"/> facing <paramref name="facing"/>, drawn by
    /// <paramref name="definition"/>, with <paramref name="seed"/> picking its wanders.</summary>
    public void Spawn(Vector3 world, Vector2 facing, EnemySpriteDefinition? definition, int seed)
    {
        _rng = new Random(seed);
        GlobalPosition = world;
        _voice = definition?.ResourcePath.GetBaseDir() ?? "";
        if (ActorScene == null) return;
        _actor = CutsceneActor.Spawn(ActorScene, Id, definition);
        _actor.ShadeInDark = true;
        AddChild(_actor);
        _actor.Place(Vector2I.Zero, Vector3.Zero, facing);
        Look?.Apply(_actor);
        _rest = RestSeconds * (0.5f + (float)_rng.NextDouble());
        if (Sleeps) FallAsleep();
    }

    /// <summary>Draw the sprite at <paramref name="shade"/> of the look's tint (1 in the lit room).</summary>
    public void SetShade(float shade)
    {
        if (_actor == null) return;
        if (Look != null) Look.Shade(_actor, shade);
        else _actor.SetShade(shade);
    }

    /// <summary>Forget the party for <see cref="StartleSeconds"/> and head home: called after a
    /// fight, so the party is not touched again where it stands.</summary>
    public void Startle()
    {
        _touched = false;
        _startle = StartleSeconds;
        if (Perch != null && Asleep) return;
        if (OnPerch) _actor?.Raise(Vector3.Zero);
        Pose("");
        _state = State.Rest;
        _rest = 0f;
        SetMoving(false);
    }

    public override void _ExitTree() => SetMoving(false);

    private void SetMoving(bool moving)
    {
        if (_actor == null) return;
        _actor.Sprite.SetMoving(moving);
        _actor.Sprite.AnimationSpeed = moving ? Mathf.Max(0.2f, Speed / ClipSpeed) : 1f;
    }

    private void Face(Vector3 heading)
    {
        if (_actor != null && (heading.X != 0f || heading.Z != 0f)) _actor.Face(new Vector2(heading.X, heading.Z));
    }
}
