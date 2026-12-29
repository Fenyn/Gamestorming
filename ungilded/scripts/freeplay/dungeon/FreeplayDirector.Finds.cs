using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.Data;
using Ungilded.Story;
using Ungilded.Terrain;

namespace Ungilded.Freeplay;

/// <summary>The things of a dungeon room the party looks at, searches and tries its skills on.</summary>
public partial class FreeplayDirector
{
    private FindPanel? _findPanel;
    private DialogueBox? _findSpeech;
    private bool _doorShows;

    /// <summary>The panel of the find the party is trying, or null.</summary>
    public FindPanel? OpenFind => _findPanel;

    /// <summary>The line a hero is saying about a room, or null.</summary>
    public string? FindLine => _findSpeech is { IsShowing: true } box ? box.PageText : null;

    private void UseFind(RoomFind find)
    {
        var state = _rooms!.FindState(find.Id);
        switch (find.Kind)
        {
            case RoomFindKind.Look: _ = LookAt(find); break;
            case RoomFindKind.Search when state != null: Take(find, state, critical: false); break;
            case RoomFindKind.Gather when _gathering.TryGetValue(find.Id, out var spot): spot.Strike(); break;
            case RoomFindKind.Use when state != null: OfferFind(find, state); break;
        }
    }

    private async Task LookAt(RoomFind find)
    {
        if (Field is not { Walker: { } walker } field) return;
        try
        {
            field.Held = true;
            if (_findSpeech == null)
            {
                _findSpeech = Dungeon!.SpeechScene.Instantiate<DialogueBox>();
                AddChild(_findSpeech);
            }
            string speaker = Session.Heroes.FirstOrDefault(hero => hero.Id == field.HeroIds[0])?.Name ?? "";
            _findSpeech.Portraits = new() { HeroFace(speaker, field.HeroIds[0]) };
            await _findSpeech.Say(new Ungilded.Story.DialogueLine { Speaker = speaker, Text = Session.Place != null && find.TripLine.Length > 0 ? find.TripLine : find.Line, TextPlace = Dungeon!.SpeechPlace });
        }
        catch (Exception e) { ShowFault(e); }
        finally { if (IsInstanceValid(field)) field.Held = false; }
    }

    /// <summary>The face the hero has everywhere else in Freeplay, as the talking box takes it.</summary>
    private static SpeakerPortraits HeroFace(string name, StringName hero)
    {
        var frames = new SpriteFrames();
        if (Ungilded.UI.UnitPortraits.For(hero, "") is { } face) frames.AddFrame("default", face);
        return new SpeakerPortraits { Speaker = name, Frames = frames, Resting = new() { [Ungilded.Story.Emotion.Neutral] = "default" } };
    }

    private void OfferFind(RoomFind find, DungeonFindState state)
    {
        var panel = OpenPanel(Field!.ScreenNodes[Field.ActiveScreen].Spots.GetNode<DungeonSpot>(find.Id));
        panel.Chosen += (hero, skill) => _ = TryFind(find, state, hero, skill);
        panel.Offer(find, Session.FindDc, Session.Heroes.Where(hero => !hero.Health.IsDead).ToList(), state.Failed);
    }

    /// <summary>Hold the party and put an empty panel beside a thing.</summary>
    private FindPanel OpenPanel(Node3D thing)
    {
        Field!.Held = true;
        CloseFind();
        var panel = _findPanel = Dungeon!.FindPanelScene.Instantiate<FindPanel>();
        AddChild(panel);
        panel.Closed += () => Guard(LeaveFind);
        if (GetViewport().GetCamera3D() is { } camera) panel.StandClearOf(camera.UnprojectPosition(thing.GlobalPosition));
        return panel;
    }

    private async Task TryFind(RoomFind find, DungeonFindState state, PF2eCharacter hero, Skill skill)
    {
        if (_findPanel is not { Choosing: true } panel) return;
        try
        {
            var result = await Session.TryFind(state, hero, skill);
            // Saved before the dice show, so that leaving the game does not take the roll back.
            bool won = result.Degree is DegreeOfSuccess.Success or DegreeOfSuccess.CriticalSuccess;
            string got = won ? TakeFrom(state, result.Degree == DegreeOfSuccess.CriticalSuccess) : "";
            Save();
            Ungilded.Audio.SoundBoard.Instance?.Play("dice");
            await panel.Roll(find, hero, result);
            await ToSignal(GetTree().CreateTimer(Dungeon!.RollHoldSeconds), SceneTreeTimer.SignalName.Timeout);
            if (_findPanel != panel || Field is not { } field) return;
            if (won)
            {
                LeaveFind();
                ShowTaken(find, got);
                return;
            }
            Ungilded.Audio.SoundBoard.Instance?.Play("gate_locked");
            if (result.Degree == DegreeOfSuccess.CriticalFailure) field.Say("Noise");
            panel.Offer(find, Session.FindDc, Session.Heroes.Where(h => !h.Health.IsDead).ToList(), state.Failed);
        }
        catch (Exception e) { ShowFault(e); }
    }

    private void Take(RoomFind find, DungeonFindState state, bool critical)
    {
        string got = TakeFrom(state, critical);
        Save();
        ShowTaken(find, got);
    }

    /// <summary>Take what a find holds. It can tell of a secret door in this very room, whose wall then has to go.</summary>
    private string TakeFrom(DungeonFindState state, bool critical)
    {
        int hidden = HiddenDoors();
        string got = Session.TakeFind(state, critical);
        _doorShows = HiddenDoors() < hidden;
        return got;
    }

    private int HiddenDoors()
    {
        var dungeon = Session.Run.Dungeon!;
        return dungeon.CurrentRoom.Doors.Count(door => door.Link >= 0 && dungeon.IsHidden(dungeon.Floor, door.Link));
    }

    private void ShowTaken(RoomFind find, string got)
    {
        if (Field is not { } field) return;
        Ungilded.Audio.SoundBoard.Instance?.Play(find.Sound);
        field.ScreenNodes[field.ActiveScreen].Spots.GetNode<DungeonSpot>(find.Id).ShowGlint(false);
        field.UseRoomThing(find.Id);
        if (_doorShows) field.Refresh();
        _doorShows = false;
        field.Say(got);
    }

    private void LeaveFind()
    {
        CloseFind();
        if (Field != null) Field.Held = false;
    }

    private void CloseFind()
    {
        if (_findPanel is not { } panel) return;
        _findPanel = null;
        panel.QueueFree();
    }

    /// <summary>Look for the hidden finds near the leader.</summary>
    private void LookForFinds(Vector2 at)
    {
        if (_rooms is not { } rooms || Session.Run.Dungeon!.Here.Foes.Count > 0) return;
        foreach (var (find, state) in rooms.HiddenHere())
        {
            var place = rooms.PlaceOf(find);
            if (new Vector2(place.X, place.Z).DistanceTo(at) > Dungeon!.SearchReach) continue;
            bool seen = Session.Spot(state);
            Save();
            if (!seen) continue;
            Field!.ScreenNodes[Field.ActiveScreen].Spots.GetNode<DungeonSpot>(find.Id).ShowGlint(true);
            Ungilded.Audio.SoundBoard.Instance?.Play("ui_focus");
        }
    }
}
