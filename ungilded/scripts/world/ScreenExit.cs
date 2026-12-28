using System;
using Godot;
using Ungilded.UI;

namespace Ungilded.World;

/// <summary>How an exit is used: on contact (a seam walked across) or on the interact action while
/// the leader stands on it (a ladder, a way out).</summary>
public enum ExitTrigger
{
    Automatic,
    Interact,
}

/// <summary>A way off a field screen, and the tile the party arrives on when it enters through this
/// exit from elsewhere. A <see cref="TargetScreen"/> of <see cref="LeaveTarget"/> leaves the field;
/// an empty one is an error the reader reports. The host sets <see cref="Leader"/> and
/// <see cref="Trigger"/>; only the leader's body uses the exit.</summary>
public partial class ScreenExit : Area3D
{
    public const string LeaveTarget = ScreenExitData.LeaveTarget;

    [Export] public string Id { get; set; } = "";

    [Export] public string TargetScreen { get; set; } = "";

    [Export] public string TargetExit { get; set; } = "";

    /// <summary>True for a climb by stairs (stone steps); false for a ladder.</summary>
    [Export] public bool Stairs { get; set; }

    /// <summary>The story spot that opens this exit: a spot id of this screen, or "screen:spot".
    /// Empty for an exit that is always open. Written from the exit line's <c>gate</c> word.</summary>
    [Export] public string Gate { get; set; } = "";

    /// <summary>True when <see cref="Gate"/> names the spot that holds the gate's key: the gate opens
    /// when the party reaches it with the key, not when the spot plays. Written from the exit line's
    /// <c>key</c> word.</summary>
    [Export] public bool Keyed { get; set; }

    /// <summary>"door" or "hatch" for one the party goes through into a map on another floor. It names the sounds too:
    /// door_open and door_shut, or hatch. Written from the exit line's <c>door</c> or <c>hatch</c> word.</summary>
    [Export] public string Door { get; set; } = "";

    /// <summary>The side of the tile the door is on: 0 north, 1 east, 2 south, 3 west. The party comes in facing away from it.
    /// -1 takes the first wall beside the tile.</summary>
    [Export] public int DoorSide { get; set; } = -1;

    /// <summary>True for a door into a place whose model stands open: the key cue says "Enter". Leave it false on the way back out.
    /// Written from the exit line's <c>open</c> word. A script that swings the door sets it too.</summary>
    [Export] public bool StandsOpen { get; set; }

    /// <summary>True when this exit leaves the field instead of leading to a screen.</summary>
    public bool LeavesField => TargetScreen == LeaveTarget;

    /// <summary>The body that uses the exit. Null means none does.</summary>
    public Node3D? Leader { get; set; }

    public ExitTrigger Trigger { get; set; } = ExitTrigger.Interact;

    /// <summary>The leader used the exit: walked onto an automatic one, or pressed interact on an
    /// interact one.</summary>
    public event Action<ScreenExit>? Used;

    /// <summary>The leader stepped onto (true) or off (false) an interact exit, so a host can show
    /// the key to press.</summary>
    public event Action<Node3D, bool>? LeaderStanding;

    private bool _leaderInside;

    /// <summary>True while the leader's body is inside the exit.</summary>
    public bool LeaderInside => _leaderInside;

    public override void _Ready()
    {
        BodyEntered += OnBodyEntered;
        BodyExited += OnBodyExited;
    }

    private void OnBodyExited(Node3D body)
    {
        if (Leader == null || body != Leader) return;
        _leaderInside = false;
        if (Trigger == ExitTrigger.Interact) LeaderStanding?.Invoke(this, false);
    }

    public override void _Process(double delta)
    {
        if (Trigger != ExitTrigger.Interact || !_leaderInside || !InputMap.HasAction(InputNames.Interact)) return;
        if (Input.IsActionJustPressed(InputNames.Interact)) Used?.Invoke(this);
    }

    private void OnBodyEntered(Node3D body)
    {
        if (Leader == null || body != Leader) return;
        _leaderInside = true;
        if (Trigger == ExitTrigger.Automatic) Used?.Invoke(this);
        else LeaderStanding?.Invoke(this, true);
    }
}
