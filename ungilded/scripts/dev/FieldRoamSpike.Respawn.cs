using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Equipment;
using Ungilded.Story;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// No respawn (plan: design/onboarding/sewer_polish.md, B). On the main run, after the s5 and s3 fights:
/// a lost roamer fight restarts at once with the heroes at full HP and the Friend's kit as it was,
/// and leaves its roamer standing and unbeaten until the win; a climb to another floor and back
/// keeps <see cref="WorldState.BeatenRoamers"/> and builds no beaten roamer again; the boss spot's
/// story fight keeps it too.
/// </summary>
public partial class FieldRoamSpike
{
    /// <summary>The screen whose roamer loses once before it is beaten.</summary>
    [Export] public string DefeatScreen { get; set; } = "s8_approach";

    /// <summary>The way to the floor above and the screen it reaches.</summary>
    [Export] public string StairsScreen { get; set; } = "s8_approach";
    [Export] public string StairsExit { get; set; } = "B";
    [Export] public string UpperScreen { get; set; } = "s9_hall";
    [Export] public string UpperExit { get; set; } = "A";

    /// <summary>The beat id of the upper screen's story fight spot.</summary>
    [Export] public string StoryFightBeat { get; set; } = "scene7_boss_chamber";

    private async Task CheckNoRespawn(FieldSegment field, PartyWalker walker, Follower follower, Task run)
    {
        await CheckLostRoamerFight(field, walker, follower);
        var beaten = field.State.BeatenRoamers.ToHashSet();
        await CheckFloorChange(field, walker, follower, beaten);
        await CheckStoryFight(field, walker, follower, beaten, run);
    }

    private async Task CheckLostRoamerFight(FieldSegment field, PartyWalker walker, Follower follower)
    {
        var roamer = field.Roamers.Standing.FirstOrDefault(r => r.ScreenId == DefeatScreen);
        Check($"{DefeatScreen} has a roamer to lose to", roamer != null);
        if (roamer == null) return;
        string id = $"{roamer.ScreenId}:{roamer.Id}";
        var before = field.State.BeatenRoamers.ToHashSet();
        int callsBefore = _runner.Calls.Count;
        int runs = 0;
        string kitAtStart = "";
        bool unbeatenOnRetry = false, pendingOnRetry = false, fullOnRetry = false, kitOnRetry = false;
        _runner.FieldDefeats = 1;
        _runner.DuringFieldRun = async _ =>
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            var player = _real.Player!;
            var friend = _real.Friend!;
            if (++runs == 1)
            {
                kitAtStart = _real.FriendKitText();
                _real.Scene!.Session!.Run(() =>
                {
                    player.Health.SetCurrentHP(1);
                    friend.Equipment.Consumables.TryConsume(AlchemicalItems.AcidFlaskLesserId);
                });
                return;
            }
            unbeatenOnRetry = field.State.BeatenRoamers.SetEquals(before);
            // The parked field has freed its floor; the roamer stands again on resume unless beaten.
            pendingOnRetry = field.Suspended && field.Roamers.PendingFight?.Id == id;
            fullOnRetry = player.Health.CurrentHP == player.Health.MaxHP && friend.Health.CurrentHP == friend.Health.MaxHP;
            kitOnRetry = _real.FriendKitText() == kitAtStart;
        };

        walker.Teleport(roamer.GlobalPosition);
        follower.PlaceBehind(roamer.GlobalPosition, Vector2.Up);
        await Until(() => _runner.Calls.Count >= callsBefore + 6 && !field.Suspended && !walker.Frozen);
        _runner.DuringFieldRun = null;
        _runner.FieldDefeats = 0;

        var calls = _runner.Calls.Skip(callsBefore).ToArray();
        string[] expected = { $"prepare field {id}", $"run field {id}", $"release field {id}", $"prepare field {id}", $"run field {id}", $"release field {id}" };
        Check($"a lost roamer fight restarts at once: two prepares, runs and releases ({string.Join(", ", calls)})", calls.SequenceEqual(expected));
        Check("during the restart the lost roamer is not beaten (the beaten roamers are as they were)", unbeatenOnRetry);
        Check("during the restart the lost roamer's fight is still pending on the parked field", pendingOnRetry);
        Check($"the restart has both heroes at full HP and the Friend's kit as it was ({kitAtStart})", fullOnRetry && kitOnRetry);
        Check($"roamer {id} is beaten and gone after the win",
            field.State.BeatenRoamers.Contains((roamer.ScreenId, roamer.Id)) && !field.Roamers.Standing.Contains(roamer));
    }

    private async Task CheckFloorChange(FieldSegment field, PartyWalker walker, Follower follower, HashSet<(string, string)> beaten)
    {
        int floor = field.CurrentFloor;
        await Climb(field, walker, follower, StairsScreen, StairsExit, UpperScreen);
        Check($"the stairs reach {UpperScreen} on floor {field.CurrentFloor} from floor {floor}",
            field.Floor.ActiveScreen == UpperScreen && field.CurrentFloor != floor);
        Check($"a floor change leaves the beaten roamers as they were ({beaten.Count})", field.State.BeatenRoamers.SetEquals(beaten));

        await Climb(field, walker, follower, UpperScreen, UpperExit, StairsScreen);
        var back = field.Roamers.Standing.Select(r => (r.ScreenId, r.Id)).ToArray();
        int authored = field.Floor.Plan.Screens.Values.Sum(def => def.Roamers.Count);
        int beatenHere = field.Floor.Plan.Screens.Sum(s => s.Value.Roamers.Count(r => beaten.Contains((s.Key, r.Id))));
        Check($"back on floor {field.CurrentFloor} no beaten roamer stands again ({back.Length} of {authored} stand, {beatenHere} beaten)",
            field.CurrentFloor == floor && !back.Any(beaten.Contains) && back.Length == authored - beatenHere);
        Check("the climb back leaves the beaten roamers as they were", field.State.BeatenRoamers.SetEquals(beaten));
        await Climb(field, walker, follower, StairsScreen, StairsExit, UpperScreen);
    }

    private async Task CheckStoryFight(FieldSegment field, PartyWalker walker, Follower follower, HashSet<(string, string)> beaten, Task run)
    {
        var spot = field.Floor.Plan.Screens[UpperScreen].Spots.FirstOrDefault(s => s.BeatId == StoryFightBeat);
        Check($"{UpperScreen} has the {StoryFightBeat} spot", spot.Id != null);
        if (spot.Id == null) return;
        int callsBefore = _runner.Calls.Count;
        bool Won() => _runner.Calls.Skip(callsBefore).Any(c => c.StartsWith("release ", StringComparison.Ordinal))
            && !field.Suspended && !walker.Frozen && _director.Fade.IsClear && !_director.Dialogue.IsShowing;
        var at = field.Floor.TileCentre(UpperScreen, spot.Tile);
        walker.Teleport(at);
        follower.PlaceBehind(at, Vector2.Up);
        for (float waited = 0; !run.IsCompleted && !Won() && waited < WaitTimeoutSeconds; waited += (float)GetProcessDeltaTime())
        {
            if (_director.Narration.IsShowing) _director.Narration.Advance();
            else if (_director.Dialogue.IsShowing) _director.Dialogue.Advance();
            for (int i = 0; i < PressGapFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        var calls = _runner.Calls.Skip(callsBefore).ToArray();
        Check($"the {StoryFightBeat} spot played its story fight and gave the party back on {field.Floor.ActiveScreen} ({string.Join(", ", calls)})",
            !run.IsCompleted && Won() && field.Floor.ActiveScreen == UpperScreen && calls.Any(c => c.StartsWith("run ", StringComparison.Ordinal) && !c.StartsWith("run field", StringComparison.Ordinal)));
        Check($"a story fight leaves the beaten roamers as they were ({_director.World.BeatenRoamers.Count})",
            _director.World.BeatenRoamers.SetEquals(beaten));
    }

    /// <summary>Stand on an exit, press interact and wait until the party stands on <paramref name="target"/>.
    /// Every roamer is startled first, so none touches the party on the way.</summary>
    private async Task Climb(FieldSegment field, PartyWalker walker, Follower follower, string screen, string exit, string target)
    {
        foreach (var roamer in field.Roamers.Standing) roamer.Startle();
        var at = field.Floor.ExitCentre(screen, exit);
        walker.Teleport(at);
        follower.PlaceBehind(at, Vector2.Up);
        for (int i = 0; i < 3; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Input.ActionPress(InputNames.Interact);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Input.ActionRelease(InputNames.Interact);
        await Until(() => field.Floor.ActiveScreen == target && !field.Jumping && !walker.Frozen);
    }
}
