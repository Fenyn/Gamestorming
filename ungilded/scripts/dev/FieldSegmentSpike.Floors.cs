using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Look;
using Ungilded.Terrain;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// Floors: a climb through an interact exit frees this floor and builds the other inside the fade
/// dip, lands the party one tile in from the arrival exit on the new floor's ground, lights the
/// arrival room, keeps the played spots, leaves no node of the old floor behind, and re-sets the lit
/// rect and the cutaway rect for the new floor. A jump between two exits on one floor moves the
/// party without a rebuild.
/// </summary>
public partial class FieldSegmentSpike
{
    /// <summary>Most seconds one floor may take to free and build, so it fits inside a climb.</summary>
    [Export] public float FloorBuildLimitSeconds { get; set; } = 0.8f;

    private async Task Climb(FieldSegment field, Node3D leader, string screen, string exit, string toScreen, string toExit)
    {
        int floor = field.World.FloorOf[toScreen];
        var played = field.State.PlayedSpots.ToHashSet();
        var oldScreens = field.Floor.Screens.Values.Cast<Node>().ToList();
        var oldViews = field.Stage.GetChildren().OfType<MapView3D>().Cast<Node>().ToList();

        await MoveTo(leader, field.Floor.ExitCentre(screen, exit));
        Check($"standing on {screen}:{exit} does not climb", !field.Jumping);
        Check($"the key cue shows over {screen}:{exit}", field.Cue.CueOver is ScreenExit { Id: var over } && over == exit);
        await Interact();
        Check($"interact on {screen}:{exit} starts a climb", field.Jumping);
        await WaitMove(field);

        double seconds = field.LastFloorBuildSeconds;
        GD.Print($"  [info] floor {floor} built in {seconds:0.000} s");
        Check($"floor {floor} is built (got {field.CurrentFloor}) in {seconds:0.000} s, under {FloorBuildLimitSeconds} s",
            field.CurrentFloor == floor && seconds < FloorBuildLimitSeconds);

        var at = GridSpaceTile(leader);
        var target = Tile(field.Party.Arrival(toScreen, toExit).At);
        Check($"the climb put the leader one tile in from {toScreen}:{toExit}, on ({target.x}, {target.y}) (got {at.x}, {at.y})",
            at == target && at != field.Floor.Plan.ExitTile(toScreen, toExit));
        if (field.Party.Walker is { } walker)
        {
            float floorY = field.Floor.Ground.HeightAt(walker.GlobalPosition);
            Check($"the walker stands on floor {floor}'s ground (y {walker.GlobalPosition.Y:0.000}, floor {floorY:0.000})",
                Mathf.IsEqualApprox(walker.GlobalPosition.Y, floorY) && Tile(walker.GlobalPosition) == target);
        }
        Check($"after the climb {toScreen} is lit (got {field.Floor.ActiveScreen})", field.Floor.ActiveScreen == toScreen);
        Check("the key cue hides after the climb", field.Cue.CueOver == null);
        Check($"played spots carry over ({string.Join(", ", played)})", played.All(field.State.PlayedSpots.Contains));
        Check($"{screen}:{exit} is recorded as used", field.State.UsedExits.Contains((screen, exit)));

        int left = oldScreens.Count(IsInstanceValid) + oldViews.Count(IsInstanceValid);
        Check($"no screen or terrain node of the old floor is left ({left})", left == 0);
        var hosted = field.RoomLayer.GetChildren().OfType<ScreenScene>().Select(s => s.ScreenId).ToHashSet();
        Check($"%Rooms holds only floor {floor}'s screens ({string.Join(", ", hosted)})",
            hosted.SetEquals(field.Floor.Plan.Screens.Keys));

        var room = field.Floor.RoomRects[toScreen];
        var lit = new Vector4(room.Position.X, room.Position.Y, room.End.X, room.End.Y);
        Check($"look_board_rect is {toScreen}'s rect {lit} (got {field.Rooms.LitRect})", field.Rooms.LitRect.IsEqualApprox(lit));
        int margin = field.Stage.Skirt?.Margin ?? 0;
        var rect = field.Stage.Cutaway?.WorldRect ?? Vector4.Zero;
        var origin = new Vector2(field.Floor.Plan.Origin.x - margin, field.Floor.Plan.Origin.y - margin);
        Check($"cutaway_rect starts at floor {floor}'s origin {origin} (got {rect})", new Vector2(rect.X, rect.Y) == origin);

        await WaitPhysics();
        Check($"arriving on {toScreen}:{toExit} does not climb back", !field.Jumping);
    }

    /// <summary>While the host holds the party, the party is frozen, an interact exit does nothing,
    /// and a spot walked onto waits; released, the spot plays if the leader still stands on it.</summary>
    private async Task CheckHold(FieldSegment field, Node3D leader)
    {
        field.Held = true;
        Check("held, the walker and follower are frozen", field.Party.Walker?.Frozen == true && field.Party.Companion?.Frozen == true);
        await MoveTo(leader, field.Floor.ExitCentre(S2, "C"));
        await Interact();
        Check($"held, E on {S2}:C does nothing", !field.Jumping && field.CurrentFloor == field.World.FloorOf[S2]);

        var waiting = field.Floor.Plan.Screens
            .SelectMany(pair => pair.Value.Spots.Select(s => (Screen: pair.Key, Spot: s)))
            .FirstOrDefault(p => p.Spot.Kind is StorySpotKind.Enter or StorySpotKind.Cross
                && !field.State.PlayedSpots.Contains((p.Screen, p.Spot.Id)));
        if (waiting.Screen != null)
        {
            await MoveTo(leader, field.Floor.TileCentre(waiting.Screen, waiting.Spot.Tile));
            Check($"held, {waiting.Screen} spot {waiting.Spot.Id} waits", !field.State.PlayedSpots.Contains((waiting.Screen, waiting.Spot.Id)));
            field.Held = false;
            Check($"released, {waiting.Screen} spot {waiting.Spot.Id} plays", field.State.PlayedSpots.Contains((waiting.Screen, waiting.Spot.Id)));
        }
        else
        {
            GD.Print("  [info] every contact spot on this floor has played; the deferred spot check is skipped");
            field.Held = false;
        }
        Check("released, the walker and follower move again", field.Party.Walker?.Frozen == false && field.Party.Companion?.Frozen == false);
    }

    /// <summary>A jump to an exit on the built floor (a stand-in for a ladder inside one floor)
    /// moves the leader without freeing the floor.</summary>
    private async Task CheckSameFloorJump(FieldSegment field, Node3D leader)
    {
        var view = field.Stage.GetChildren().OfType<MapView3D>().FirstOrDefault();
        int floor = field.CurrentFloor;
        _ = field.JumpAsync(S1, "B");
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Check("a same-floor jump starts", field.Jumping);
        await WaitMove(field);
        var target = Tile(field.Party.Arrival(S1, "B").At);
        Check($"the same-floor jump lands one tile in from {S1}:B on {target} (got {GridSpaceTile(leader)})",
            GridSpaceTile(leader) == target);
        Check("the same-floor jump keeps the floor and its terrain",
            field.CurrentFloor == floor && view != null && IsInstanceValid(view) && view.IsInsideTree());
    }
}
