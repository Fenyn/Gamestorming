using Godot;
using PF2e.MapGen;
using Ungilded.World;

namespace Ungilded.Audio;

/// <summary>The sound of a walked field: the score of the room the party is in, and its footsteps on the ground there.</summary>
public partial class FieldSounds : Node
{
    /// <summary>A move longer than this in one tick is a jump to another place.</summary>
    private const float JumpMetres = 0.5f;

    [Export] public FieldSegment Field { get; set; } = null!;
    [Export] public float StrideMetres { get; set; } = 0.95f;

    /// <summary>The follower's steps against the leader's.</summary>
    [Export] public float FollowerDb { get; set; } = -7f;

    /// <summary>The floor of a map, by screen id, where the rule below does not fit: "wood" for a room with boards.</summary>
    [Export] public Godot.Collections.Dictionary<string, string> RoomSteps { get; set; } = new();

    /// <summary>Under the open sky, steps on paving sound of stone.</summary>
    [Export] public bool HearsPaving { get; set; }

    /// <summary>The score whose ambience a map takes in place of its own, by screen id, to fit the hour its look shows.</summary>
    [Export] public Godot.Collections.Dictionary<string, string> AmbienceOf { get; set; } = new();

    private string _room = "";
    private Vector3 _leaderAt, _followerAt;
    private float _leaderWent, _followerWent;

    public override void _ExitTree()
    {
        if (SoundBoard.Instance is { } board) board.Ear = null;
    }

    public override void _PhysicsProcess(double delta)
    {
        if (Field.Party.Walker is not { } leader || !IsInstanceValid(leader)) return;
        if (SoundBoard.Instance is { } board) board.Ear = leader;
        // While the host holds the party a story beat may have its own score.
        if (!Field.Held && Field.Floor.ActiveScreen.Length > 0 && Field.Floor.ActiveScreen != _room)
        {
            _room = Field.Floor.ActiveScreen;
            SoundBoard.Instance?.EnterScene("room:" + _room, AmbienceOf.TryGetValue(_room, out var hour) ? hour : "");
        }
        Walk(leader, ref _leaderAt, ref _leaderWent, 0f);
        if (Field.Party.Followers.Count > 0 && Field.Party.Followers[0] is { } follower && IsInstanceValid(follower))
            Walk(follower, ref _followerAt, ref _followerWent, FollowerDb);
    }

    private void Walk(Node3D body, ref Vector3 at, ref float went, float volumeDb)
    {
        var now = body.GlobalPosition;
        float moved = new Vector2(now.X - at.X, now.Z - at.Z).Length();
        at = now;
        if (moved > JumpMetres) return;
        went = moved < 0.0005f ? Mathf.Min(went, StrideMetres * 0.5f) : went + moved;
        if (went < StrideMetres) return;
        went = 0f;
        SoundBoard.Instance?.Play("step_" + Surface(now), volumeDb);
    }

    private string Surface(Vector3 at) => RoomSteps.TryGetValue(Field.Floor.ActiveScreen, out var floor) ? floor : (Field.Floor.Ground.RoleAt(at), Field.Party.UnderOpenSky) switch
    {
        (TileRole.Water, _) => "water",
        (TileRole.Bridge, true) => "wood",
        (TileRole.Bridge, false) => "metal",
        (_, true) when HearsPaving && Field.Floor.Ground.IsStone(at) => "stone",
        (_, true) => "grass",
        _ => "stone",
    };
}
