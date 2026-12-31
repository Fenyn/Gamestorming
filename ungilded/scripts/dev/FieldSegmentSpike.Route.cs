using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Terrain;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// The full sewer route with the real party, on routes found from the painted screens: from s2 west
/// into s4 and down s4's ladder to floor −1, through s5 and s7 into s8, up s8's stairs to floor +1
/// in s9, then back down to floor −1 and up s5's ladder to floor 0. Each walk checks the rooms it
/// lights on the way, each climb where the party lands, and each floor prints its sizes and build
/// time. Rendered, it saves an overview of floors −1 and +1.
/// </summary>
public partial class FieldSegmentSpike
{
    private const string S4 = "s4_junction";
    private const string S5 = "s5_collector_walk";
    private const string S7 = "s7_cistern";
    private const string S8 = "s8_approach";
    private const string S9 = "s9_hall";

    private static readonly StringName GroundTextureParameter = "ground_texture";

    /// <summary>Bytes in a megabyte, for the bake size line.</summary>
    private const double Megabyte = 1024.0 * 1024.0;

    private async Task CheckFullRoute(FieldSegment field)
    {
        if (field.Party.Walker is not { } walker) return;
        field.Party.Leader = walker;
        PrintFloor(field);
        if (!Headless) await CheckRealInputClimb(field, walker);

        // This walk is about the rooms and floors; field_gates_spike checks the gates themselves.
        foreach (var exit in field.Definitions.SelectMany(d => d.Exits))
            if (exit.GateSpot is { } gate) field.MarkPlayed(gate.Screen, gate.Spot);

        await WalkToExit(field, walker, S4, "B", new[] { (S2, S4) });
        await ClimbParty(field, walker, S4, "B", S5, "A");
        await CheckThickWalls(field, walker);
        if (!Headless) await OverviewShot(field, "field_floor_minus1.png");

        await WalkToExit(field, walker, S8, "B", new[] { (S5, S7), (S7, S8) });
        await ClimbParty(field, walker, S8, "B", S9, "A");
        if (!Headless) await OverviewShot(field, "field_floor_plus1.png");

        await WalkToExit(field, walker, S9, "A", System.Array.Empty<(string, string)>());
        await ClimbParty(field, walker, S9, "A", S8, "B");
        await WalkToExit(field, walker, S5, "A", new[] { (S8, S7), (S7, S5) });
        await ClimbParty(field, walker, S5, "A", S4, "B");
        await CheckFailedMove(field, walker);
        await CheckSuspend(field, walker);
    }

    /// <summary>A jump that fails (to an exit that does not exist) gives the party back and brings
    /// the fade up instead of leaving the screen black.</summary>
    private async Task CheckFailedMove(FieldSegment field, PartyWalker walker)
    {
        GD.Print("  [info] the next error is a jump to a missing exit, on purpose");
        field.StartJump(S2, MissingExit);
        await WaitSeconds(JumpTimeoutSeconds);
        Check($"a failed jump to {S2}:{MissingExit} ends: the fade is clear, nothing moves and the party is free",
            field.Fade.IsClear && !field.Jumping && !walker.Frozen);
    }

    /// <summary>An exit id no picture uses.</summary>
    private const string MissingExit = "missing";

    /// <summary>Range, metres, the follower must stand from the walker after a resume.</summary>
    [Export] public float ResumeGapMin { get; set; } = 0.3f;
    [Export] public float ResumeGapMax { get; set; } = 2f;

    /// <summary>Park the field with the party in s2 and bring it back: nothing of the floor stays
    /// while parked, the look lets go, and the party, the lit room and the played spots return.</summary>
    private async Task CheckSuspend(FieldSegment field, PartyWalker walker)
    {
        var (spot, _) = field.Party.Arrival(S2, "A");
        walker.Teleport(spot);
        await WaitPhysics();
        var tile = Tile(walker.GlobalPosition);
        var played = field.State.PlayedSpots.ToHashSet();
        var screens = field.Floor.Screens.Values.Cast<Node>().ToList();

        await field.SuspendAsync();
        int left = screens.Count(IsInstanceValid) + field.RoomLayer.GetChildCount()
            + field.Stage.GetChildren().OfType<MapView3D>().Count();
        Check($"suspended, nothing of the floor is left ({left} nodes)", left == 0 && field.Suspended);
        Check("suspended, the cutaway is off and the look lets go of its halo",
            field.Stage.Cutaway == null && field.Stage.Look is { HaloOn: false });
        Check("suspended, the field is hidden", !field.Visible);

        await field.ResumeAsync();
        var back = Tile(walker.GlobalPosition);
        Check($"resumed on floor 0 with the party back on {tile} (got {back}, floor {field.CurrentFloor})",
            back == tile && field.CurrentFloor == 0 && field.Visible);
        Check($"resumed, {S2} is lit (got {field.Floor.ActiveScreen})", field.Floor.ActiveScreen == S2);
        Check($"resumed, the played spots are kept ({played.Count})", played.SetEquals(field.State.PlayedSpots));
        var state = field.Stage.Cutaway?.State ?? Vector4.Zero;
        Check($"resumed, cutaway_state is on again ({state})", Mathf.IsEqualApprox(state.W, field.Stage.OpenRoomCut ? 2f : 1f));
        if (field.Party.Companion is { } follower)
        {
            float apart = follower.GlobalPosition.DistanceTo(walker.GlobalPosition);
            Check($"resumed, the follower stands {ResumeGapMin} to {ResumeGapMax} m from the walker ({apart:0.00} m)",
                apart >= ResumeGapMin && apart <= ResumeGapMax);
        }
        Check("resumed, the look is on again", field.Stage.Look is { HaloOn: true } || field.Stage.Look?.Visible == true);
    }

    /// <summary>The climb down s2's ladder and back with the player's own input: the walk actions
    /// and the interact key go through <see cref="Input.ParseInputEvent"/>, as from a keyboard.
    /// Rendered only: a headless run has no window to take the events.</summary>
    private async Task CheckRealInputClimb(FieldSegment field, PartyWalker walker)
    {
        walker.DebugMove = null;
        foreach (var (screen, exit, toScreen, toExit) in new[] { (S2, "C", S3, "A"), (S3, "A", S2, "C") })
        {
            var tile = field.Floor.Plan.ExitTile(screen, exit);
            Check($"walking with the walk keys reaches {screen}:{exit} {tile}", await KeyWalkTo(walker, tile));
            Check($"the key cue shows over {screen}:{exit}", field.Cue.CueOver is ScreenExit { Id: var over } && over == exit);
            await PressInteractKey();
            Check($"the interact key on {screen}:{exit} starts the climb", field.Jumping);
            await WaitMove(field);
            Check($"the interact key took the party to {toScreen} on floor {field.World.FloorOf[toScreen]} (got {field.CurrentFloor}, {field.Floor.ActiveScreen})",
                field.CurrentFloor == field.World.FloorOf[toScreen] && field.Floor.ActiveScreen == toScreen);
        }
        walker.DebugMove = Vector2.Zero;
    }

    /// <summary>Hold the walk action that points the walker at <paramref name="tile"/> under the
    /// camera until it stands near the tile's centre.</summary>
    private async Task<bool> KeyWalkTo(PartyWalker walker, PF2e.Vector2Int tile)
    {
        var centre = FieldRoute.Centre(tile);
        StringName? held = null;
        int frames = Mathf.RoundToInt(WalkToSeconds * Engine.PhysicsTicksPerSecond);
        bool arrived = false;
        for (int i = 0; i < frames && !arrived; i++)
        {
            var offset = centre - new Vector2(walker.GlobalPosition.X, walker.GlobalPosition.Z);
            arrived = offset.Length() < KeyArriveMetres;
            var input = PartyDrive.ToInput(walker, new Vector3(offset.X, 0f, offset.Y).Normalized());
            string? name = Mathf.Abs(input.X) > Mathf.Abs(input.Y)
                ? (input.X > 0 ? InputNames.WalkRight : InputNames.WalkLeft)
                : (input.Y > 0 ? InputNames.WalkDown : InputNames.WalkUp);
            StringName? want = arrived ? null : new StringName(name);
            if (want != held)
            {
                if (held != null) Input.ParseInputEvent(new InputEventAction { Action = held, Pressed = false });
                if (want != null) Input.ParseInputEvent(new InputEventAction { Action = want, Pressed = true });
                held = want;
            }
            await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        }
        if (held != null) Input.ParseInputEvent(new InputEventAction { Action = held, Pressed = false });
        await WaitPhysics();
        return arrived;
    }

    /// <summary>Metres from a tile's centre at which a key walk stops.</summary>
    [Export] public float KeyArriveMetres { get; set; } = 0.15f;

    private const string S6 = "s6_antechamber";

    /// <summary>s5's walk seen from yaw 270, degrees: its thick west block is on that side.</summary>
    [Export] public float S5SightYaw { get; set; } = 270f;

    /// <summary>The party where the thick wall blocks of floor −1 stood in front of it: in s6's
    /// vault from the room's start yaw, and midway along s5's walk from
    /// <see cref="S5SightYaw"/>. No full-height wall may hide either member. The party goes back to
    /// s5's arrival tile after.</summary>
    private async Task CheckThickWalls(FieldSegment field, PartyWalker walker)
    {
        if (field.Party.Companion is not { } follower) return;
        // The vault is where its prop (the skeleton) lies, else where its first spot is.
        var s6 = field.Floor.Plan.Screens[S6];
        var inVault = s6.Props.Count > 0
            ? new PF2e.Vector2Int(s6.Props[0].Tile.X, s6.Props[0].Tile.Y)
            : s6.Spots[0].Tile;
        var vault = field.Floor.Plan.Global(S6, inVault);
        await SightAt(field, walker, follower, vault, field.Floor.Plan.Screens[S6].StartYaw, $"{S6} vault");

        var walk = FieldRoute.Find(field, Tile(field.Party.Arrival(S5, "A").At), field.Floor.Plan.ExitTile(S5, "B"), walker.MaxStepHeight);
        if (walk.Count > 0) await SightAt(field, walker, follower, walk[walk.Count / 2], S5SightYaw, $"{S5} walk");
        else Check($"{S5}'s walk has a route", false);

        var (home, inward) = field.Party.Arrival(S5, "A");
        walker.Teleport(home);
        follower.PlaceBehind(home, inward);
        field.Camera.TurnTo(field.Floor.Plan.Screens[S5].StartYaw, 0);
        await WaitPhysics();
    }

    private async Task SightAt(FieldSegment field, PartyWalker walker, Follower follower, PF2e.Vector2Int tile, float yaw, string label)
    {
        var at = FieldRoute.Centre(tile);
        walker.Teleport(new Vector3(at.X, 0f, at.Y));
        var behind = Sides.Select(s => new PF2e.Vector2Int(tile.x + s.x, tile.y + s.y)).FirstOrDefault(t => FieldRoute.IsFloor(field, t));
        var back = FieldRoute.Centre(behind);
        follower.Teleport(new Vector3(back.X, 0f, back.Y));
        field.Camera.TurnTo(yaw, 0);
        await WaitSeconds(CameraSettleSeconds);
        SightCheck(field, walker, follower, $"{label} at yaw {yaw:0}");
    }

    /// <summary>Walk the party onto an exit along the found route and check the rooms it lit, in order.</summary>
    private async Task WalkToExit(FieldSegment field, PartyWalker walker, string screen, string exit,
        IReadOnlyList<(string From, string To)> expected)
    {
        var rooms = new List<(string From, string To)>();
        void Record(string from, string to) => rooms.Add((from, to));
        field.ActiveRoomChanged += Record;

        var from = Tile(walker.GlobalPosition);
        var to = field.Floor.Plan.ExitTile(screen, exit);
        var route = FieldRoute.Find(field, from, to, walker.MaxStepHeight);
        Check($"a route joins {from} to {screen}:{exit} {to} ({route.Count} tiles)", route.Count > 0);
        bool arrived = route.Count > 0;
        foreach (var corner in FieldRoute.Corners(route))
            arrived &= await PartyDrive.WalkTo(this, walker, FieldRoute.Centre(corner), WalkToSeconds);
        Check($"the walker reaches {screen}:{exit}", arrived && Tile(walker.GlobalPosition) == to);
        if (route.Count == 0)
        {
            // Carry on from the exit so the climbs after it still run; the failed checks above stand.
            walker.Teleport(field.Floor.ExitCentre(screen, exit));
            await WaitPhysics();
        }
        field.ActiveRoomChanged -= Record;

        int at = 0;
        foreach (var step in expected)
        {
            int found = rooms.IndexOf(step, at);
            Check($"on the way to {screen}:{exit} the lit room goes {step.From} -> {step.To} ({string.Join(", ", rooms)})", found >= 0);
            if (found >= 0) at = found + 1;
        }
    }

    /// <summary>Press interact on the exit the walker stands on and check the landing on the new floor.</summary>
    private async Task ClimbParty(FieldSegment field, PartyWalker walker, string screen, string exit, string toScreen, string toExit)
    {
        int floor = field.World.FloorOf[toScreen];
        await Interact();
        Check($"interact on {screen}:{exit} starts a climb", field.Jumping);
        await WaitMove(field);
        double seconds = field.LastFloorBuildSeconds;
        Check($"floor {floor} is built (got {field.CurrentFloor}) in {seconds:0.000} s, under {FloorBuildLimitSeconds} s",
            field.CurrentFloor == floor && seconds < FloorBuildLimitSeconds);
        var target = Tile(field.Party.Arrival(toScreen, toExit).At);
        var at = Tile(walker.GlobalPosition);
        Check($"the party lands one tile in from {toScreen}:{toExit} on {target} (got {at}, y {walker.GlobalPosition.Y:0.00})",
            at == target && Mathf.IsEqualApprox(walker.GlobalPosition.Y, field.Floor.Ground.HeightAt(walker.GlobalPosition)));
        Check($"{toScreen} is lit (got {field.Floor.ActiveScreen})", field.Floor.ActiveScreen == toScreen);
        PrintFloor(field);
        await WaitPhysics();
        await TorchFlamesRound(field, $"floor {field.CurrentFloor}");
    }

    /// <summary>The torch flame check from the follow camera's start yaw and each 90 degree turn.</summary>
    private async Task TorchFlamesRound(FieldSegment field, string label)
    {
        var rig = field.Camera;
        float start = rig.Yaw, pitch = rig.Pitch;
        for (float turn = TorchYawStep; turn <= FullTurn; turn += TorchYawStep)
        {
            rig.SetOrbit(start + turn, pitch);
            for (int i = 0; i < CutFollowFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            CheckTorchFlames(field, $"{label} yaw {start + turn:0}");
        }
        rig.SetOrbit(start, pitch);
    }

    private const float FullTurn = 360f;

    /// <summary>One line per built floor: merged and skirt size, the ground atlas and its bake size,
    /// and the build time.</summary>
    private void PrintFloor(FieldSegment field)
    {
        var plan = field.Floor.Plan;
        var skirt = field.Stage.Skirt?.Layout;
        var atlas = GroundAtlas(field.Stage);
        string bake = atlas == null
            ? "no ground atlas"
            : $"atlas {atlas.GetWidth()}x{atlas.GetHeight()} px, {atlas.GetData().Length / Megabyte:0.0} MB";
        GD.Print($"  [info] floor {plan.Floor}: merged {plan.Layout.Width}x{plan.Layout.Height}, "
            + $"skirt {skirt?.Width ?? 0}x{skirt?.Height ?? 0}, {bake}, built in {field.LastFloorBuildSeconds:0.000} s");
    }

    private static Image? GroundAtlas(TerrainStage stage)
    {
        foreach (var view in stage.GetChildren().OfType<MapView3D>())
            foreach (var child in view.GetChildren())
            {
                if (child is not MeshInstance3D { Mesh: { } mesh }) continue;
                for (int s = 0; s < mesh.GetSurfaceCount(); s++)
                    if (mesh.SurfaceGetMaterial(s) is ShaderMaterial material
                        && material.GetShaderParameter(GroundTextureParameter).As<Texture2D>() is { } texture)
                        return texture.GetImage();
            }
        return null;
    }
}
