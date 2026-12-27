using System;
using System.Threading.Tasks;
using Godot;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// Holding and moving the party of a <see cref="FieldSegment"/>. The party is frozen exactly while
/// the host holds it for a beat (<see cref="Held"/>) or a jump or climb runs; this file is the only
/// writer of the walker's and follower's <c>Frozen</c>. Moves run awaited, with any error reported,
/// and stop at the next await once the segment is freed.
/// </summary>
public partial class FieldSegment
{
    /// <summary>Seconds a climb holds the screen black, counted from the start of the floor build.</summary>
    [Export] public float ClimbDipSeconds { get; set; } = 0.4f;

    private bool _held;
    private bool _moving;

    /// <summary>True while the host holds the party for a beat. Exits and spots do nothing then.</summary>
    public bool Held
    {
        get => _held;
        set
        {
            // Holding a held party again would stop the walk of whoever a scene still moves.
            if (_held && value) return;
            _held = value;
            if (_cue != null) _cue.Quiet = value;
            ApplyFrozen();
            SetGlints();
            if (value) return;
            OpenAfterLines();
            SettleSteps();
            PlayDeferredSpots();
            CueStanding();
        }
    }

    /// <summary>True while a jump's or a climb's fade dip runs.</summary>
    public bool Jumping => _moving;

    /// <summary>True while the party is held or moving.</summary>
    public bool Blocked => _held || _moving;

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
        _moving = true;
        ApplyFrozen();
        HideCue();
    }

    internal void EndMove()
    {
        _moving = false;
        ApplyFrozen();
        PlayDeferredSpots();
    }

    /// <summary>Put the party one tile in from an exit of the built floor and light its room. With
    /// <paramref name="turn"/> the camera also takes the room's start yaw (after a climb, which has
    /// no previous room).</summary>
    internal void LandAt(string screen, string exitId, bool turn)
    {
        var (target, inward) = Arrival(screen, exitId);
        PlaceParty(target, inward);
        SetActiveRoom(screen, false);
        if (turn) TurnCamera(StartYawOf(screen));
        Camera.SnapToFollowTarget();
    }

    /// <summary>Teleport the leader and every party member to <paramref name="at"/>, then stand the
    /// follower behind the leader along <paramref name="facing"/>. Where the follower finds no room
    /// behind or beside the leader, or stands on someone, it takes the first floor tile around the leader within a step,
    /// so it never stands on the leader.</summary>
    private void PlaceParty(Vector3 at, Vector2 facing)
    {
        at = OpenFloor(at);
        if (Leader != null) Place(Leader, at);
        foreach (var child in Party.GetChildren())
            if (child is Node3D member && member != Leader) Place(member, at);
        if (Companion == null) return;
        var lead = Leader?.GlobalPosition ?? at;
        Companion.PlaceBehind(lead, facing);
        if ((Companion.GlobalPosition.DistanceTo(lead) < Companion.Gap * HalfGap || IsTaken(Companion.GlobalPosition)) && FreeTileBeside(lead) is { } beside)
            Companion.Teleport(beside);
        PlaceCrowd(facing);
    }

    /// <summary>The nearest floor to <paramref name="at"/> where the leader stands clear and can walk to the room's exits.</summary>
    private Vector3 OpenFloor(Vector3 at)
    {
        if (Plan.RoomAt(GridSpace.WorldToGrid(at)) is not { } screen || Plan.Screens[screen].Exits is not { Count: > 0 } exits)
            return Ground.ClearBeside(at, PartyWalker.BodyRadius);
        return Ground.OpenBeside(at, Arrival(screen, exits[0].Id).At, PartyWalker.BodyRadius);
    }

    /// <summary>Share of the follower's gap under which it counts as standing on the leader.</summary>
    private const float HalfGap = 0.5f;

    /// <summary>The centre of the first of the eight tiles around <paramref name="lead"/> that is room
    /// floor within a step of the leader's floor, one with nobody on it if there is one, or null.</summary>
    private Vector3? FreeTileBeside(Vector3 lead)
    {
        var tile = GridSpace.WorldToGrid(lead);
        float step = Walker?.MaxStepHeight ?? 0f;
        Vector3? shared = null;
        for (int dy = -1; dy <= 1; dy++)
            for (int dx = -1; dx <= 1; dx++)
            {
                if (dx == 0 && dy == 0) continue;
                var near = new PF2e.Vector2Int(tile.x + dx, tile.y + dy);
                var centre = new Vector3(near.x + 0.5f, 0f, near.y + 0.5f);
                if (!Plan.IsFloor(near) || !Ground.TryHeightAt(centre, out float height) || Mathf.Abs(height - lead.Y) > step || Ground.Clearance(centre) < Follower.PlaceRoom) continue;
                if (!IsTaken(centre)) return centre;
                shared ??= centre;
            }
        return shared;
    }

    private void ApplyFrozen()
    {
        bool frozen = Blocked;
        if (Walker != null) Walker.Frozen = frozen;
        foreach (var follower in _followers) follower.Frozen = frozen && Walker?.March == null;
        foreach (var mouth in _mouths) mouth.Quiet = frozen;
        FreezeRoamers(frozen);
    }

    /// <summary>Teleport a party member so a follower drops its recorded path.</summary>
    private static void Place(Node3D member, Vector3 at)
    {
        switch (member)
        {
            case PartyWalker walker: walker.Teleport(at); break;
            case Follower follower: follower.Teleport(at); break;
            default: member.GlobalPosition = at; break;
        }
    }
}
