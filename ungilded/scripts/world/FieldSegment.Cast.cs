using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Story;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>
/// The field's actors as a dialogue line's stage cues name them (<see cref="IFieldCast"/>). A hero id
/// is the walker or the one of the <see cref="Followers"/> that draws that hero; <see cref="Speakers"/> maps a line's speaker
/// to a hero id. A <see cref="FieldFigure"/> of the map
/// plays its own id. Any other id is a creature of the pack that stepped out last: each new id takes the
/// next of its creatures in line order and keeps it until the next pack steps out.
/// </summary>
public partial class FieldSegment : IFieldCast
{
    /// <summary>The hero id that speaks each speaker's lines: "The Player" to "player".</summary>
    [Export] public Godot.Collections.Dictionary<string, StringName> Speakers { get; set; } = new();

    private readonly Dictionary<StringName, FieldPack> _castCreatures = new();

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
        if (Leader is { } leader) Companion?.PlaceBehind(leader.GlobalPosition, Vector2.Left);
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
        if (actor.Sprite.Lying != LyingPose.None || _people.Values.Any(person => person.Seated && person.Actor == actor)) return true;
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
    private CutsceneActor? HeroOf(string speaker) =>
        !_voices.TryGetValue(speaker, out var id) && !Speakers.TryGetValue(speaker, out id) ? null : ActorNode(id) switch
        {
            PartyWalker walker => walker.Actor,
            Follower follower => follower.Actor,
            FieldFigure figure => figure.Actor,
            _ => null,
        };

    /// <summary>The field node that plays <paramref name="id"/>, or null.</summary>
    private Node3D? ActorNode(StringName id)
    {
        if (_doubles.TryGetValue(id, out var other)) id = other;
        if (Walker != null && Walker.HeroId == id) return Walker;
        if (_followers.FirstOrDefault(f => f.HeroId == id) is { } follower) return follower;
        if (_figures.Any(f => IsInstanceValid(f) && f.ActorId == id)) return FigureOf(id);
        if (_castCreatures.TryGetValue(id, out var bound) && IsInstanceValid(bound)) return bound;
        var next = SteppedOutPacks.FirstOrDefault(p => !_castCreatures.Values.Contains(p));
        if (next == null) return null;
        _castCreatures[id] = next;
        return next;
    }
}
