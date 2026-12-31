using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Content;
using Ungilded.Story;
using Ungilded.Tutorial.Encounters;
using Ungilded.Terrain;
using Ungilded.UI;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// The player's own ways to the roamers. <see cref="CheckFromLadder"/>: a new director at the Field
/// beat (the party on s1), the party stood on s4's hatch, the climb down to s5, and the s5 roamer
/// touched; the floor −1 roamers are built by the climb's floor rebuild, not by the start, so the
/// touch must still reach the director. <see cref="CheckFromTitle"/>: the title scene's Prologue
/// button and the intro narration advanced, up to the player walking free where the story starts.
/// </summary>
public partial class FieldRoamSpike
{
    [Export] public PackedScene? TitleScene { get; set; }
    [Export] public string HatchScreen { get; set; } = "s4_junction";
    [Export] public string HatchExit { get; set; } = "B";
    [Export] public string LandingScreen { get; set; } = "s5_collector_walk";

    /// <summary>The spot that dries the hatch.</summary>
    [Export] public string LeverScreen { get; set; } = "s3_lower_walkway";
    [Export] public string LeverSpot { get; set; } = "3";

    /// <summary>The screen a new Prologue starts on.</summary>
    [Export] public string FirstScreen { get; set; } = "w4_loft";

    private async Task CheckFromLadder()
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        director.TitleScenePath = "";
        AddChild(director);
        QuickFades(director);
        if (director.Runner is not PrologueEncounterRunner real)
        {
            Check("from the Field beat: the Prologue uses the real encounter runner", false);
            return;
        }
        _real = real;
        var runner = new QuickWinRunner(director.Runner);
        director.Runner = runner;
        int fieldBeat = SewerStart.FieldBeat(director);
        var run = director.RunAsync(fieldBeat);
        await Until(() => director.LiveField is FieldStage && director.Fade.IsClear);
        await ClimbAndTouch("from the Field beat", director, runner, () => !run.IsCompleted);
        director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>The title's Prologue button: the scene change makes the director, which starts
    /// itself at beat 0; the intro is advanced until the player can walk.</summary>
    private async Task CheckFromTitle()
    {
        if (TitleScene == null)
        {
            Check("spike scene wires TitleScene", false);
            return;
        }
        var title = TitleScene.Instantiate<TitleScreen>();
        GetTree().Root.AddChild(title);
        GetTree().CurrentScene = title;
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        title.StartPrologue();
        PrologueDirector? director = null;
        await Until(() => (director = GetTree().CurrentScene as PrologueDirector) != null);
        Check("the title's Prologue button makes the Prologue the current scene", director != null);
        if (director == null) return;
        director.TitleScenePath = "";
        QuickFades(director);
        Check("from the title: the Prologue uses the real encounter runner", director.Runner is PrologueEncounterRunner);
        bool Free() => director.LiveField is FieldStage { Segment.Party.Walker.Frozen: false } && director.Fade.IsClear && !director.Dialogue.IsShowing;
        for (float waited = 0; waited < WaitTimeoutSeconds && !Free(); waited += (float)GetProcessDeltaTime())
        {
            if (director.Narration.IsShowing) director.Narration.Advance();
            else if (director.Dialogue.IsShowing) director.Dialogue.Advance();
            for (int i = 0; i < PressGapFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        string on = (director.LiveField as FieldStage)?.Segment.Floor.ActiveScreen ?? "no field";
        Check($"from the title, the intro leads to {FirstScreen} with the player free to walk (on {on})", Free() && director.IsRunning && on == FirstScreen);
        GetTree().CurrentScene = this;
        director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    private void QuickFades(PrologueDirector director)
    {
        if (!Headless) return;
        director.BoardRevealSeconds = QuickFadeSeconds;
        director.BlackoutSeconds = QuickFadeSeconds;
        director.Narration.FadeSeconds = QuickFadeSeconds;
    }

    /// <summary>Stand the party on the hatch, climb, touch the landing screen's roamer and check its
    /// fight ran through <paramref name="runner"/>.</summary>
    private async Task ClimbAndTouch(string way, PrologueDirector director, QuickWinRunner runner, Func<bool> stillRunning)
    {
        _director = director;
        _runner = runner;
        if (director.LiveField is not FieldStage { Segment: var field } || field.Party.Walker is not { } walker || field.Party.Companion is not { } follower)
        {
            Check($"{way}: the Field beat opens the field with a walker and a follower", false);
            return;
        }
        int floor = field.CurrentFloor;
        Check($"{way}: the field opens on floor {floor} with only that floor's roamers ({field.Roamers.Standing.Count}), none of {LandingScreen}'s",
            field.Roamers.Standing.All(r => field.World.FloorOf[r.ScreenId] == floor) && !field.Roamers.Standing.Any(r => r.ScreenId == LandingScreen)
            && floor != field.World.FloorOf[LandingScreen]);

        field.MarkPlayed(LeverScreen, LeverSpot);
        // Onto the hatch, past s4's story spot if it lies on the way (its fight wins at once).
        var hatch = field.Floor.ExitCentre(HatchScreen, HatchExit);
        walker.Teleport(hatch);
        follower.PlaceBehind(hatch, Vector2.Up);
        await AdvanceLines();
        await Until(() => !walker.Frozen && !field.Blocked);
        walker.Teleport(hatch);
        for (int i = 0; i < 3; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        string before = $"blocked {field.Blocked}, cue over {field.Cue.CueOver?.Name}, walker at {GridSpace.WorldToGrid(walker.GlobalPosition)} "
            + $"for exit tile {field.Floor.Plan.ExitTile(HatchScreen, HatchExit)}, dialogue {director.Dialogue.IsShowing}";
        Input.ActionPress(InputNames.Interact);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Input.ActionRelease(InputNames.Interact);
        await Until(() => field.CurrentFloor == field.World.FloorOf[LandingScreen] && !field.Jumping);
        Check($"{way}: interact on {HatchScreen}:{HatchExit} climbs down to {LandingScreen} (floor {field.CurrentFloor}; before the press: {before})",
            field.Floor.ActiveScreen == LandingScreen);
        var roamer = field.Roamers.Standing.FirstOrDefault(r => r.ScreenId == LandingScreen);
        Check($"{way}: the climb built {LandingScreen}'s roamer ({field.Roamers.Standing.Count} on the floor)", roamer != null);
        if (roamer == null) return;

        string id = $"{roamer.ScreenId}:{roamer.Id}";
        FieldEncounter? fought = null;
        field.RoamerTouched += e => fought ??= e;
        var under = roamer.GlobalPosition;
        walker.Teleport(under);
        follower.PlaceBehind(under, Vector2.Up);
        string release = $"release field {id}";
        await Until(() => runner.Calls.Contains(release) && !field.Suspended && !walker.Frozen);
        Check($"{way}: touching {id} after the climb reaches the director and runs its fight ({string.Join(", ", runner.Calls)})",
            fought?.Id == id && runner.Calls.SequenceEqual(new[] { $"prepare field {id}", $"run field {id}", release }));
        Check($"{way}: {id} is gone after the win", !field.Roamers.Standing.Any(r => r.ScreenId == roamer.ScreenId && r.Id == roamer.Id));
        await CheckChest(way, director, field, walker, follower);
        Check($"{way}: the director is still on the field", stillRunning() && director.LiveField != null);
    }

    /// <summary>E on the landing screen's chest: its items land in the holder's hands and the found
    /// line plays over the field.</summary>
    private async Task CheckChest(string way, PrologueDirector director, FieldSegment field, PartyWalker walker, Follower follower)
    {
        var chest = field.Floor.Plan.Screens[LandingScreen].Spots.FirstOrDefault(s => s.Kind == StorySpotKind.Chest);
        Check($"{way}: {LandingScreen} has a chest spot", chest.Id != null);
        if (chest.Id == null) return;
        if (!ChestLoots.TryGet(chest.BeatId, out var loot))
        {
            Check($"{way}: chest {chest.BeatId} has contents", false);
            return;
        }
        var holder = loot.Holder == LootHolder.Friend ? _real.Friend : _real.Player;
        int before = holder?.Equipment.Consumables.GetCount(loot.ItemId) ?? 0;
        var at = field.Floor.TileCentre(LandingScreen, chest.Tile);
        walker.Teleport(at);
        follower.PlaceBehind(at, Vector2.Up);
        for (int i = 0; i < 3; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Input.ActionPress(InputNames.Interact);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Input.ActionRelease(InputNames.Interact);
        await Until(() => director.Dialogue.IsShowing);
        var line = director.Dialogue.CurrentLine?.Text ?? "";
        Check($"{way}: the chest's found line shows (\"{line}\")", director.Dialogue.IsShowing && line == loot.FoundText);
        CheckNoBars(way, director, "the chest's found line");
        int after = holder?.Equipment.Consumables.GetCount(loot.ItemId) ?? 0;
        Check($"{way}: {loot.Holder} holds {loot.Count} more {loot.ItemId} ({before} -> {after})", after == before + loot.Count);
        await AdvanceLines();
        Check($"{way}: the chest is played and the party is free", field.State.PlayedSpots.Contains((LandingScreen, chest.Id)) && !walker.Frozen);
    }
}
