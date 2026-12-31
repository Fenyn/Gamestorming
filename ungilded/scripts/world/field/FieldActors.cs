using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Story;
using Ungilded.Story.Cutscene;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// The field's actors as a dialogue line's stage cues name them (<see cref="IFieldCast"/>). A hero id
/// is the walker or the one of the <see cref="FieldParty.Followers"/> that draws that hero; <see cref="Speakers"/> maps a line's speaker
/// to a hero id. A <see cref="FieldFigure"/> of the map
/// plays its own id. Any other id is a creature of the pack that stepped out last: each new id takes the
/// next of its creatures in line order and keeps it until the next pack steps out.
/// </summary>
public partial class FieldActors : Node
{
    private FieldInputs _inputs = null!;
    private PartyHold _hold = null!;
    private BuiltFloor _floor = null!;
    private FieldParty _party = null!;
    private FieldRoamers _roamers = null!;
    private FieldPeople _people = null!;

    internal void Wire(FieldInputs inputs, PartyHold hold, BuiltFloor floor, FieldParty party, FieldRoamers roamers, FieldPeople people)
    {
        _inputs = inputs;
        _hold = hold;
        _floor = floor;
        _party = party;
        _roamers = roamers;
        _people = people;
    }

    private TerrainStage Stage => _inputs.Stage;
    private OrbitCameraRig Camera => _inputs.Camera;
    private WorldState State => _inputs.State;

    /// <summary>The hero id that speaks each speaker's lines: "The Player" to "player".</summary>
    [Export] public Godot.Collections.Dictionary<string, StringName> Speakers { get; set; } = new();

    public Vector3? PositionOf(StringName id) => ActorNode(id) switch
    {
        FieldPack pack => pack.Standing,
        FieldFigure figure => figure.Standing,
        { } hero when _approaches.TryGetValue(hero, out var approach) => approach.End,
        { } node => node.GlobalPosition,
        null => null,
    };

    public bool Face(StringName id, Vector2 facing)
    {
        switch (ActorNode(id))
        {
            case PartyWalker walker: FinishApproach(walker); walker.Face(facing); return true;
            case Follower follower: FinishApproach(follower); follower.Face(facing); return true;
            case FieldPack pack: pack.Face(facing); return true;
            case WardPerson { AtWork: true } person: person.TalkTo(person.GlobalPosition + new Vector3(facing.X, 0f, facing.Y), asks: true); return true;
            case FieldFigure figure: figure.Face(facing); return true;
            default: return false;
        }
    }

    public bool ShowEmote(StringName id, Emote emote, float hold)
    {
        var actor = ActorNode(id) switch
        {
            PartyWalker walker => walker.Actor,
            Follower follower => follower.Actor,
            FieldPack pack => pack.Actor,
            FieldFigure figure => figure.Actor,
            _ => null,
        };
        if (actor == null) return false;
        actor.ShowEmote(emote, hold);
        return true;
    }

    public bool Hold(StringName id, StringName pose, bool stays = false)
    {
        var hero = ActorNode(id);
        if (ActorOf(hero) is not { } actor) return false;
        FinishWalk(hero);
        actor.Sprite.HoldPose(pose, stays);
        return true;
    }

    public void StandAbreast()
    {
        if (_party.Leader is { } leader) _party.Companion?.PlaceBehind(leader.GlobalPosition, Vector2.Left);
    }

    public bool Lie(StringName id, LyingPose pose)
    {
        if (ActorOf(ActorNode(id)) is not { } actor) return false;
        actor.Sprite.SetLying(pose);
        return true;
    }

    public bool Hop(string speaker)
    {
        if (HeroOf(speaker) is not { Visible: true } actor) return false;
        if (actor.Sprite.Lying != LyingPose.None || _people.ByReach.Values.Any(person => person.Seated && person.Actor == actor)) return true;
        actor.Hop();
        return true;
    }

    public bool ShowAccessory(string speaker, AccessoryState state)
    {
        if (HeroOf(speaker) is not { } actor) return false;
        actor.ShowAccessory(state);
        return true;
    }

    /// <summary>The hero actor that speaks <paramref name="speaker"/>'s lines, or null.</summary>
    internal CutsceneActor? HeroOf(string speaker) =>
        !_voices.TryGetValue(speaker, out var id) && !Speakers.TryGetValue(speaker, out id) ? null : ActorNode(id) switch
        {
            PartyWalker walker => walker.Actor,
            Follower follower => follower.Actor,
            FieldFigure figure => figure.Actor,
            _ => null,
        };

    /// <summary>The field node that plays <paramref name="id"/>, or null.</summary>
    internal Node3D? ActorNode(StringName id)
    {
        if (_doubles.TryGetValue(id, out var other)) id = other;
        if (_party.Walker != null && _party.Walker.HeroId == id) return _party.Walker;
        if (_party.Followers.FirstOrDefault(f => f.HeroId == id) is { } follower) return follower;
        return _people.HasFigure(id) ? _people.FigureOf(id) : _roamers.CreatureFor(id);
    }

    /// <summary>The talk under way, as <see cref="FieldTalk"/> set it.</summary>
    internal CurrentTalk? Talk { get; set; }

    private readonly Dictionary<string, StringName> _voices = new();

    /// <summary>From now on <paramref name="id"/> speaks the lines of <paramref name="speaker"/>.</summary>
    public bool Voice(string speaker, StringName id)
    {
        _voices[speaker] = id;
        return true;
    }

    /// <summary>Who acts under a name in place of the one it belongs to.</summary>
    private readonly Dictionary<StringName, StringName> _doubles = new();

    /// <summary>From now on <paramref name="other"/> acts under the name <paramref name="id"/>.</summary>
    internal void Double(StringName id, StringName other) => _doubles[id] = other;

    /// <summary>Everyone speaks and acts as themselves again.</summary>
    internal void ForgetParts()
    {
        _voices.Clear();
        _doubles.Clear();
    }
}
