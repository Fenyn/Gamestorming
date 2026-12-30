using System;
using Godot;

namespace Ungilded.World;

/// <summary>What sets off a story spot: entering the screen, stepping on the tile, examining it,
/// opening the chest that stands on it, using the save point there, or talking to a <see cref="WardPerson"/> (all three
/// examined like an Examine spot).</summary>
public enum StorySpotKind
{
    Enter,
    Cross,
    Examine,
    Chest,
    Save,
    Talk,
}

/// <summary>
/// A tile on a field screen that plays a story beat. The host sets <see cref="ScreenId"/> and
/// <see cref="Leader"/>; only the leader's body counts. An Examine, Chest or Save spot raises
/// <see cref="Entered"/> on the interact action while the leader is inside, every other kind as the
/// leader's body enters.
/// </summary>
public partial class StorySpot : Area3D
{
    private static readonly StringName InteractAction = Ungilded.UI.InputNames.Interact;

    [Export] public string Id { get; set; } = "";

    [Export] public StorySpotKind Kind { get; set; } = StorySpotKind.Enter;

    [Export] public string BeatId { get; set; } = "";

    /// <summary>Tiles the spot covers, east by south from its north-west tile. The node stands at the
    /// centre of that area and its box is sized to it.</summary>
    [Export] public Vector2I Size { get; set; } = Vector2I.One;

    /// <summary>Metres above the floor the key cue floats here, or 0 for the field's own height.</summary>
    [Export] public float CueHeight { get; set; }

    /// <summary>What the key does here, for the key cue. Empty: the word for its kind (<see cref="CueVerbs"/>).</summary>
    [Export] public string Verb { get; set; } = "";

    /// <summary>True for a thing that only gets a line said about it. It shows its key up close and no mark from afar.</summary>
    [Export] public bool LookOnly { get; set; }

    /// <summary>The models the key cue lights up. Empty: the field finds what stands here.</summary>
    [Export] public GeometryInstance3D[] LitThings { get; set; } = Array.Empty<GeometryInstance3D>();

    /// <summary>The screen this spot belongs to, set by the host.</summary>
    public string ScreenId { get; set; } = "";

    /// <summary>The body that sets the spot off. Null means none does.</summary>
    public Node3D? Leader { get; set; }

    /// <summary>Screen id, spot id, kind, beat id.</summary>
    public event Action<string, string, StorySpotKind, string>? Entered;

    /// <summary>The leader stepped onto (true) or off (false) an Examine spot, so a host can show
    /// the key to press.</summary>
    public event Action<Node3D, bool>? LeaderStanding;

    private bool _leaderInside;

    /// <summary>True while the leader's body is inside the spot.</summary>
    public bool LeaderInside => _leaderInside;

    public override void _Ready()
    {
        BodyEntered += OnBodyEntered;
        BodyExited += OnBodyExited;
        SetProcess(IsExamined);
    }

    /// <summary>True for a spot the interact action sets off (Examine, Chest, Save) rather than contact.</summary>
    public bool IsExamined => Kind is StorySpotKind.Examine or StorySpotKind.Chest or StorySpotKind.Save or StorySpotKind.Talk;

    public override void _Process(double delta)
    {
        if (!_leaderInside || !InputMap.HasAction(InteractAction)) return;
        if (Devices.InputDevice.InteractPressed) Raise();
    }

    private void OnBodyEntered(Node3D body)
    {
        if (Leader == null || body != Leader) return;
        _leaderInside = true;
        if (!IsExamined) Raise();
        else LeaderStanding?.Invoke(this, true);
    }

    private void OnBodyExited(Node3D body)
    {
        if (Leader == null || body != Leader) return;
        _leaderInside = false;
        if (IsExamined) LeaderStanding?.Invoke(this, false);
    }

    private void Raise() => Entered?.Invoke(ScreenId, Id, Kind, BeatId);
}
