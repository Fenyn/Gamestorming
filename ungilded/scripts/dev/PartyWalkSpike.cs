using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Settings;
using Ungilded.Terrain;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// Walks the party on two field screens along routes set in the scene, so a repainted screen needs
/// new numbers only. On the first screen the walker spawns on the start exit's tile with the follower
/// on it and the camera rig following from the screen's start yaw. Checks the field camera pose, the
/// run and walk paces and the clip rate, a wall, a channel, the ramps, the input yaw latch across a
/// snap, the follower, the camera's follow point, the sight line at every snapped yaw, and that a
/// released drag does not snap. On the second screen it freezes the party, places it with
/// <see cref="Follower.PlaceBehind"/>, snaps the camera, and checks a channel and its plank. Rendered,
/// it saves the party on the first screen's walkway.
/// </summary>
public partial class PartyWalkSpike : SpikeBase
{
    [Export] public PackedScene? Screen { get; set; }
    [Export] public PackedScene? SecondScreen { get; set; }
    [Export] public PackedScene? WalkerScene { get; set; }
    [Export] public PackedScene? FollowerScene { get; set; }
    [Export] public string StartExit { get; set; } = "A";

    /// <summary>Camera start yaw on each screen, degrees.</summary>
    [Export] public float StartYaw { get; set; } = 90f;
    [Export] public float SecondStartYaw { get; set; }

    [Export] public string ShotDirectory { get; set; } = "";
    [Export] public string ShotFile { get; set; } = "party_walk_s1.png";
    [Export] public Vector2I ShotSize { get; set; } = new(1600, 900);

    /// <summary>Longest walk to one point before the spike gives up, seconds.</summary>
    [Export] public float WalkToSeconds { get; set; } = 15f;

    [Export] public float FollowerReach { get; set; } = 2f;
    [Export] public float FollowerMinGap { get; set; } = 1.2f;

    /// <summary>Seconds stood still before the follower and camera checks.</summary>
    [Export] public float SettleSeconds { get; set; } = 1f;

    private PartyWalker _walker = null!;
    private Follower _follower = null!;
    private OrbitCameraRig _rig = null!;
    private TerrainStage? _stage;

    /// <summary>What <see cref="FieldSegment"/> does on the field: the cutaway keeps the party in
    /// view, so a wall that stands in front of a bay drops while a party member is behind it.</summary>
    public override void _Process(double delta)
    {
        if (_stage == null || !IsInstanceValid(_stage)) return;
        _stage.Cutaway?.SetFigures(new[] { _walker.GlobalPosition, _follower.GlobalPosition });
    }

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);
        Check("scenes are assigned", Screen != null && SecondScreen != null && WalkerScene != null && FollowerScene != null);
        if (Screen == null || SecondScreen == null || WalkerScene == null || FollowerScene == null) return;
        foreach (var action in new[] { InputNames.WalkLeft, InputNames.WalkRight, InputNames.WalkUp, InputNames.WalkDown, InputNames.Run, InputNames.Interact })
            Check($"input action {action} exists", InputMap.HasAction(action));

        var (screen, stage) = await Load(Screen);
        if (stage == null) return;
        var def = GridMapLayoutReader.Read(screen);
        var exit = def.Exits.FirstOrDefault(e => e.Id == StartExit);
        Check($"exit {StartExit} exists", exit.Id == StartExit);
        var start = screen.ToGlobal(screen.TileCentre(exit.Tile));

        _walker = WalkerScene.Instantiate<PartyWalker>();
        AddChild(_walker);
        _walker.DebugMove = Vector2.Zero;
        _follower = FollowerScene.Instantiate<Follower>();
        _follower.Target = _walker;
        AddChild(_follower);
        SetGround(stage);
        _walker.Teleport(start);
        _follower.Teleport(start);

        _rig = GetNode<OrbitCameraRig>("%CameraRig");
        var combatPose = (_rig.Yaw, _rig.Pitch, _rig.Camera.Fov);
        _rig.Follow(_walker, StartYaw);
        Check("following uses the exploration zoom slot", _rig.Following && _rig.ZoomSlot == CameraZoomSlot.Exploration);
        CheckPose(StartYaw, "s1 start");

        await CheckPaces();
        await CheckWall();
        await CheckBarrier("s1 channel", ChannelApproach, ChannelDirection, ChannelEdge);
        await CheckCorner();
        await CheckRamp();
        // After a long walk one way, so the follower trails at its full gap.
        await Settle();
        if (!Headless)
            Check($"{ShotFile} saved", SaveViewportCapture(ShotDirectory.PathJoin(ShotFile), ShotSize) == Error.Ok);
        await CheckLatch();
        await Settle();
        CheckParty();
        CheckFollowPoint();
        await CheckSight(stage, "s1");
        await CheckDragRelease();

        RemoveChild(screen);
        screen.QueueFree();
        (_, stage) = await Load(SecondScreen);
        if (stage == null) return;
        SetGround(stage);
        _rig.Follow(_walker, SecondStartYaw);
        await CheckPlacement();
        CheckPose(SecondStartYaw, "s2 start");
        await CheckBarrier("s2 channel", SecondChannelApproach, SecondChannelDirection, SecondChannelEdge);
        await CheckPlank();
        await CheckLead();
        await CheckFollowerCorner();
        await CheckTurnTo();
        await CheckSight(stage, "s2");
        await CheckDialogue();
        CheckCollisionSwitch();

        _rig.Unfollow();
        Check("unfollow restores the combat zoom slot", !_rig.Following && _rig.ZoomSlot == CameraZoomSlot.Combat);
        Check("unfollow restores the combat yaw, pitch and field of view",
            (_rig.Yaw, _rig.Pitch, _rig.Camera.Fov) == combatPose);
    }

    private async Task<(ScreenScene Screen, TerrainStage? Stage)> Load(PackedScene scene)
    {
        var screen = scene.Instantiate<ScreenScene>();
        AddChild(screen);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        var stage = screen.Stage;
        Check($"{screen.ScreenId} built its stage", stage?.HeightMap.HasTerrain == true);
        return (screen, stage);
    }

    private void SetGround(TerrainStage stage)
    {
        _stage = stage;
        var ground = new FieldGround(stage.HeightMap, stage.Layout,
            new Vector2I(Mathf.RoundToInt(stage.GlobalPosition.X), Mathf.RoundToInt(stage.GlobalPosition.Z)));
        _walker.Ground = ground;
        _follower.Ground = ground;
    }

    private void CheckParty()
    {
        var lead = _walker.GlobalPosition;
        var trail = _follower.GlobalPosition;
        float gap = lead.DistanceTo(trail);
        var facing = new Vector3(_walker.Facing.X, 0f, _walker.Facing.Y);
        float behind = (lead - trail).Dot(facing);
        Check($"follower within {FollowerReach} m and clear of the leader by {FollowerMinGap} m ({gap:0.00})",
            gap <= FollowerReach && gap >= FollowerMinGap);
        Check($"follower behind the walker ({behind:0.00} m along its facing)", behind > 0f);
        Check("party stands still", !_walker.IsMoving && !_follower.IsMoving);
    }

    private Task Walk(Vector3 direction, float seconds) => PartyDrive.Walk(this, _walker, direction, seconds);

    private Task<bool> WalkTo(Vector2 point) => PartyDrive.WalkTo(this, _walker, point, WalkToSeconds);

    private async Task Settle()
    {
        _walker.DebugMove = Vector2.Zero;
        await WaitSeconds(SettleSeconds);
    }
}
