using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Props;

namespace Ungilded.World;

/// <summary>Finds what the key cue lights up for an exit or a spot: the person, the chest, the ladder. A place with nothing
/// of its own to show gets none, and the words stand alone.</summary>
public partial class FieldSegment
{
    /// <summary>Metres round a thing's box in which its model stands, where only their names tie the two together.</summary>
    [Export] public float CueNameReach { get; set; } = 1.2f;

    /// <summary>The longest model taken by its name, metres corner to corner. A longer one is part of the street.</summary>
    [Export] public float CueNameSize { get; set; } = 5f;

    /// <summary>The things to look at whose name also fits a model that is not theirs.</summary>
    [Export] public string[] CueUnlit { get; set; } = { "look_drain", "look_stair", "outer_wall" };

    private const float FlatThing = 0.1f;

    /// <summary>A shorter last word of a name, as in "ward_3", names nothing.</summary>
    private const int ShortestName = 3;

    private static readonly string[] DoorNames = { "door" }, HatchNames = { "hatch", "ladder", "gate" };

    private Vector2I CueTile(Node3D area)
    {
        var tile = Plan.Merged(Ungilded.Terrain.GridSpace.WorldToGrid(area.GlobalPosition));
        return new Vector2I(tile.x, tile.y);
    }

    private IReadOnlyList<GeometryInstance3D> CueThings(Node3D area) => area switch
    {
        ScreenExit exit => ExitThings(exit),
        StorySpot spot => SpotThings(spot),
        _ => Array.Empty<GeometryInstance3D>(),
    };

    private IReadOnlyList<GeometryInstance3D> SpotThings(StorySpot spot)
    {
        if (_people.TryGetValue(spot, out var person))
        {
            if (person.Actor is { } actor) return new[] { actor.Sprite };
            if (person.LitThings.Length > 0) return person.LitThings;
            if (Stage.Look?.Dressing?.DetailAt(CueTile(spot)) is { } detail) return Models(detail);
            string name = person.Name.ToString().ToLowerInvariant(), word = name[(name.LastIndexOf('_') + 1)..].TrimEnd('s');
            return CueUnlit.Contains(name) || word.Length < ShortestName ? Array.Empty<GeometryInstance3D>() : Named(spot.ScreenId, spot.GlobalPosition, word);
        }
        if (spot.LitThings.Length > 0) return spot.LitThings;
        if (SecretBy(spot) is { } secret) return secret.Lit;
        var dressing = Stage.Look?.Dressing;
        if (dressing?.BodyItemBy(spot.BeatId) is { } item) return new[] { item };
        // The spot of a seen find holds only its glint.
        if (Stage.FindDrawn(spot.Id) is { } find) return new[] { find };
        var own = Models(spot);
        if (own.Count > 0) return own;
        return dressing?.ThingAt(spot.Kind == StorySpotKind.Chest ? ChestTile(spot) : CueTile(spot)) is { } thing ? Models(thing) : Array.Empty<GeometryInstance3D>();
    }

    private IReadOnlyList<GeometryInstance3D> ExitThings(ScreenExit exit)
    {
        var own = Models(exit);
        if (own.Count > 0) return own;
        if (Stage.Look?.Dressing?.ClimbAt(CueTile(exit)) is { } climb) return Models(climb);
        return exit.Door.Length == 0 ? Array.Empty<GeometryInstance3D>()
            : Named(_exitScreen[exit], exit.GlobalPosition, exit.Door == "door" ? DoorNames : HatchNames);
    }

    /// <summary>The person under <paramref name="root"/>, or else its models. A flat one is a mark, a light or a picture on the floor.</summary>
    private static IReadOnlyList<GeometryInstance3D> Models(Node root)
    {
        var all = Under(root).Where(thing => thing.IsVisibleInTree()).ToList();
        if (all.OfType<Combat.BillboardSpriteAnimator>().FirstOrDefault() is { } person) return new[] { person };
        var models = all.OfType<MeshInstance3D>().Where(IsModel).ToList();
        return models.Count > 0 ? models : all.OfType<Sprite3D>().OrderByDescending(sprite => sprite.GetAabb().Size.LengthSquared()).Take(1).ToList();
    }

    private static bool IsModel(MeshInstance3D thing) =>
        thing.Mesh is not (null or QuadMesh or PlaneMesh) && WorldBox(thing).Size.Y > FlatThing;

    /// <summary>The model nearest to a place whose name holds one of <paramref name="names"/>, and any that stands on it, as the
    /// upper half of a ladder.</summary>
    private IReadOnlyList<GeometryInstance3D> Named(string screen, Vector3 at, params string[] names)
    {
        if (!_screens.TryGetValue(screen, out var map)) return Array.Empty<GeometryInstance3D>();
        var found = Under(map).OfType<MeshInstance3D>()
            .Where(thing => names.Any(name => thing.Name.ToString().Contains(name, StringComparison.OrdinalIgnoreCase)) && thing.IsVisibleInTree() && IsModel(thing))
            .Select(thing => (Thing: thing, Box: WorldBox(thing)))
            .Where(found => found.Box.Size.Length() <= CueNameSize && Beyond(found.Box, at) <= CueNameReach)
            .OrderBy(found => Beyond(found.Box, at)).ThenBy(found => found.Box.Position.Y).ToList();
        return found.Where((next, i) => i == 0 || StandsOn(next.Box, found[0].Box)).Select(next => next.Thing).ToList();
    }

    private static bool StandsOn(Aabb upper, Aabb lower) =>
        upper.Position.Y > lower.GetCenter().Y && upper.Position.Y <= lower.End.Y
        && Flat(upper.GetCenter() - lower.GetCenter()).Length() < Flat(lower.Size).Length() * 0.5f;

    /// <summary>Metres along the floor from a place to the side of a box.</summary>
    private static float Beyond(Aabb box, Vector3 at) => Flat(at.Clamp(box.Position, box.End) - at).Length();

    private static Aabb WorldBox(VisualInstance3D thing) => thing.GlobalTransform * thing.GetAabb();

    private static IEnumerable<GeometryInstance3D> Under(Node root)
    {
        foreach (var child in root.GetChildren())
        {
            if (child is GeometryInstance3D thing) yield return thing;
            foreach (var deeper in Under(child)) yield return deeper;
        }
    }

    private string CueVerb(Node3D area) => area switch
    {
        StorySpot { Verb.Length: > 0 } spot => spot.Verb,
        ScreenExit exit => CueVerbs.For(exit),
        StorySpot spot when _people.TryGetValue(spot, out var person) =>
            person.Verb.Length > 0 ? person.Verb : person.Actor == null ? CueVerbs.Look : CueVerbs.For(StorySpotKind.Talk),
        StorySpot spot when Stage.Look?.Dressing?.BodyItemBy(spot.BeatId) != null => CueVerbs.Take,
        StorySpot spot when WorksGate(spot) => CueVerbs.Pull,
        StorySpot spot => CueVerbs.For(spot.Kind),
        _ => CueVerbs.Fallback,
    };
}
