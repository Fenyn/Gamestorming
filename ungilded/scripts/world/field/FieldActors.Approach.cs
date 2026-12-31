using System.Collections.Generic;
using Godot;
using Ungilded.Props;
using Ungilded.Story.Cutscene;
using static Ungilded.World.FloorPlane;

namespace Ungilded.World;

/// <summary>The party's walk up to a dead body or a wall symbol while a scene holds it. A cue that turns or poses a hero
/// still on the way puts it at the end of its walk first.</summary>
public partial class FieldActors
{
    private sealed record Approach(Tween Tween, Vector3 End, Vector2 Facing);

    private readonly Dictionary<Node3D, Approach> _approaches = new();

    internal bool AnyWalks => _approaches.Count > 0;

    internal bool Walks(Node3D hero) => _approaches.ContainsKey(hero);

    /// <summary>Metres a hero still has to walk, or 0 for one who stands.</summary>
    internal float MetresLeft(Node3D hero) =>
        _approaches.TryGetValue(hero, out var approach) ? Flat(approach.End - hero.GlobalPosition).Length() : 0f;

    /// <summary>Walk the hero <paramref name="id"/> straight to <paramref name="offset"/> from the body,
    /// then turn it to the body. False when there is no body or no floor within a step leads there.</summary>
    public bool ApproachBody(StringName id, Vector2 offset) =>
        Stage.Look?.Dressing?.BodyAt is { } body && ApproachPlace(id, body, offset);

    public bool ApproachSigil(StringName id, Vector2 offset) => Sigil is { } sigil && ApproachPlace(id, sigil.GlobalTransform, offset);

    private bool ApproachPlace(StringName id, Transform3D body, Vector2 offset)
    {
        if (_party.Walker == null) return false;
        var hero = ActorNode(id);
        if (hero is not (PartyWalker or Follower)) return false;
        var from = hero.GlobalPosition;
        var right = (body.Basis.X with { Y = 0f }).Normalized();
        var outward = (body.Basis.Z with { Y = 0f }).Normalized();
        var end = body.Origin + right * offset.X + outward * offset.Y;
        return WalkTo(hero, end, Flat(body.Origin - end));
    }

    /// <summary>Walk a hero straight to <paramref name="end"/>, then turn it to <paramref name="facing"/>. Going
    /// <paramref name="backwards"/> it has that facing all the way.</summary>
    internal bool WalkTo(Node3D hero, Vector3 end, Vector2 facing, float? speed = null, bool backwards = false, float eases = 0f, bool offFloor = false)
    {
        FinishApproach(hero);
        var from = hero.GlobalPosition;
        end.Y = from.Y;
        // Someone who stands off the floor walks back onto it.
        offFloor |= _floor.Ground?.TryHeightAt(from, out _) == false;
        if (_party.Walker == null || !offFloor && !_party.ClearFloor(from, end)) return false;
        float metres = Flat(end - from).Length();
        float pace = speed ?? _party.Walker.WalkSpeed;
        Turn(hero, backwards ? facing : Flat(end - from));
        ActorOf(hero)?.Sprite.SetPace(true, pace, _party.Walker.ClipSpeed, backwards);
        var eased = new WalkPace(Mathf.Max(metres, 0.01f), pace, eases);
        float rate = -1f;
        var tween = CreateTween();
        _approaches[hero] = new Approach(tween, end, facing);
        tween.TweenMethod(Callable.From<float>(share =>
        {
            // The player took the party back early: the hero goes on from where it is.
            if (!_hold.Held) { _approaches.Remove(hero); _arrivals.Remove(hero); tween.Kill(); FieldParty.Place(hero, hero.GlobalPosition); return; }
            float t = share * eased.Seconds;
            var at = from.Lerp(end, eases > 0f ? eased.MetresAt(t) / eased.Metres : share);
            if (eases > 0f && ActorOf(hero)?.Sprite is { } sprite)
            {
                if (rate < 0f) rate = sprite.AnimationSpeed;
                sprite.AnimationSpeed = rate * eased.ShareAt(t);
            }
            hero.GlobalPosition = at with { Y = _floor.Ground?.HeightAt(at) ?? at.Y };
        }), 0f, 1f, Mathf.Max(eased.Seconds, 0.01f));
        tween.TweenCallback(Callable.From(() =>
        {
            if (rate >= 0f && ActorOf(hero)?.Sprite is { } sprite) sprite.AnimationSpeed = 1f;
            FinishApproach(hero);
        }));
        return true;
    }

    internal void FinishApproach(Node3D? hero)
    {
        if (hero == null || !_approaches.Remove(hero, out var approach)) return;
        approach.Tween.Kill();
        FieldParty.Place(hero, approach.End);
        Turn(hero, approach.Facing);
        Arrived(hero);
    }

    internal static void Turn(Node3D hero, Vector2 facing)
    {
        if (hero is PartyWalker walker) walker.Face(facing);
        else if (hero is Follower follower) follower.Face(facing);
    }

    internal static CutsceneActor? ActorOf(Node3D? node) => node switch
    {
        PartyWalker walker => walker.Actor,
        Follower follower => follower.Actor,
        FieldFigure figure => figure.Actor,
        _ => null,
    };

    internal SewerSigil? Sigil => (Stage.Look?.Dressing as SewerDressing)?.Sigil is { } sigil && IsInstanceValid(sigil) ? sigil : null;
}
