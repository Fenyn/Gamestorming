using System;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.World;

/// <summary>
/// Holding and moving the party of a <see cref="FieldSegment"/>. The party is frozen exactly while
/// the host holds it for a beat (<see cref="Held"/>) or a jump or climb runs. Moves run awaited, with any error reported,
/// and stop at the next await once the segment is freed.
/// </summary>
public partial class FieldSegment
{
    /// <summary>Seconds a climb holds the screen black, counted from the start of the floor build.</summary>
    [Export] public float ClimbDipSeconds { get; set; } = 0.4f;

    /// <summary>Seconds the last climb took to free one floor and build the next.</summary>
    public double LastFloorBuildSeconds => _transition.LastBuildSeconds;

    /// <summary>True while the host holds the party for a beat. Exits and spots do nothing then.</summary>
    public bool Held
    {
        get => _hold.Held;
        set
        {
            // Holding a held party again would stop the walk of whoever a scene still moves.
            if (_hold.Held && value) return;
            _hold.Held = value;
            Cue.SetQuiet(value);
            ApplyFrozen();
            Interactions.SetGlints();
            if (value) return;
            Gates.OpenAfterLines();
            People.SettleSteps();
            PlayDeferredSpots();
            Cue.CueStanding();
        }
    }

    /// <summary>True while a jump's or a climb's fade dip runs.</summary>
    public bool Jumping => _hold.Moving;

    /// <summary>True while the party is held or moving.</summary>
    public bool Blocked => _hold.Blocked;

    /// <summary>Run a move to its end, reporting any error instead of dropping it. A failed move
    /// gives the party back and brings the fade up, so a bad exit never leaves the screen black.</summary>
    private async void RunMove(Func<Task> move)
    {
        try
        {
            await move();
        }
        catch (Exception e)
        {
            GD.PushError($"[FieldSegment] move failed: {e}");
            if (!IsInstanceValid(this)) return;
            EndMove();
            await Fade.FadeOut(JumpDipSeconds);
        }
    }

    /// <summary>Start a jump to an exit of this floor, as an interact exit does: awaited, with any
    /// failure reported and undone.</summary>
    public void StartJump(string screen, string exitId) => RunMove(() => JumpAsync(screen, exitId));

    /// <summary>Cut the party to an exit on this floor under a short dip of the fade. The party
    /// stands still through the dip; on landing the follower stands behind the leader and the camera
    /// is on them.</summary>
    public async Task JumpAsync(string screen, string exitId)
    {
        BeginMove();
        try
        {
            await Fade.FadeIn(JumpDipSeconds);
            if (!IsInstanceValid(this)) return;
            LandAt(screen, exitId, turn: false);
            await Fade.FadeOut(JumpDipSeconds);
        }
        finally
        {
            if (IsInstanceValid(this)) EndMove();
        }
    }

    /// <summary>Freeze the party and hide the cue for a jump or a climb.</summary>
    internal void BeginMove()
    {
        _hold.Moving = true;
        ApplyFrozen();
        Cue.HideCue();
    }

    internal void EndMove()
    {
        _hold.Moving = false;
        ApplyFrozen();
        PlayDeferredSpots();
    }

    /// <summary>Free the built floor and build the one that holds <paramref name="screen"/>. The caller lands the party.</summary>
    internal void SwapFloor(string screen)
    {
        _builder.TearDownFloor();
        _builder.BuildFloor(World.FloorOf[screen]);
    }

    /// <summary>Take another painting of a map whose floor does not stand now. The party finds it when it comes back.</summary>
    internal void ReplaceScreen(PackedScene scene) => _builder.ReplaceScreen(scene, StartScreen);

    /// <summary>Put the party one tile in from an exit of the built floor and light its room. With
    /// <paramref name="turn"/> the camera also takes the room's start yaw (after a climb, which has
    /// no previous room).</summary>
    internal void LandAt(string screen, string exitId, bool turn)
    {
        var (target, inward) = Party.Arrival(screen, exitId);
        Party.PlaceParty(target, inward);
        SetActiveRoom(screen, false);
        if (turn) Rooms.TurnCamera(Rooms.StartYawOf(screen));
        Camera.SnapToFollowTarget();
    }

    private void ApplyFrozen()
    {
        bool frozen = Blocked;
        Party.Freeze(frozen);
        foreach (var mouth in Dressing.Mouths) mouth.Quiet = frozen;
        Roamers.FreezeRoamers(frozen);
    }
}
