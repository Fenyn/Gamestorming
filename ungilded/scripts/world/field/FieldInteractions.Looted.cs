using System;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>
/// What the party has emptied: an opened chest stands open, and what a body's spots have taken no
/// longer lies by it. Both follow from <see cref="WorldState.PlayedSpots"/>, so a new floor build shows them again.
/// </summary>
public partial class FieldInteractions
{
    public bool TakeProp(StringName id) => Stage.Look?.Dressing?.TakeBodyItem(id) == true;

    /// <summary>Show every chest opened this run as emptied, and take what the played spots took from a
    /// body. What the beat <paramref name="keepFor"/> takes stays.</summary>
    internal void ShowLooted(string keepFor = "")
    {
        foreach (var spot in _floor.Spots)
        {
            if (!State.PlayedSpots.Contains((spot.ScreenId, spot.Id))) continue;
            if (spot.Kind == StorySpotKind.Chest) OpenChest(spot);
            else if (spot.BeatId != keepFor)
                foreach (var item in Stage.Look?.Dressing?.BodyItemsTakenBy(spot.BeatId) ?? System.Array.Empty<StringName>()) TakeProp(item);
        }
    }

    /// <summary>Metres a chest's collider lies inside its model on every side.</summary>
    private const float ChestInset = 0.05f;

    /// <summary>Give every chest a collider. The dressing has none, since the boards of the fights use the same chests.</summary>
    internal void WireChests()
    {
        foreach (var spot in _floor.Spots)
        {
            if (spot.Kind != StorySpotKind.Chest || Stage.Look?.Dressing?.ThingAt(ChestTile(spot)) is not { } chest) continue;
            var models = DrawnModels.Models(chest);
            if (models.Count == 0) continue;
            var box = models.Select(model => model.GlobalTransform * model.GetAabb()).Aggregate((all, one) => all.Merge(one));
            var body = new StaticBody3D { Name = $"Chest_{spot.Id}", CollisionMask = 0 };
            body.AddChild(new CollisionShape3D { Shape = new BoxShape3D { Size = new Vector3(box.Size.X - ChestInset * 2f, ChestTall, box.Size.Z - ChestInset * 2f) } });
            _floor.Screens[spot.ScreenId].AddChild(body);
            body.GlobalPosition = box.GetCenter() with { Y = box.Position.Y + ChestTall * 0.5f };
        }
    }

    /// <summary>Metres a chest's collider stands up. The party's body starts 0.3 m over the floor.</summary>
    private const float ChestTall = 1f;

    internal void OpenChest(StorySpot spot)
    {
        Stage.Look?.Dressing?.OpenChest(ChestTile(spot));
    }

    /// <summary>The chest stands on the spot's first tile; the spot may reach over the tile before it.</summary>
    internal Vector2I ChestTile(StorySpot spot)
    {
        var tile = _floor.Plan.Merged(_floor.Plan.Global(spot.ScreenId, _floor.Plan.Screens[spot.ScreenId].Spots.First(s => s.Id == spot.Id).Tile));
        return new Vector2I(tile.x, tile.y);
    }

    /// <summary>Glint what an examined spot can take now. Nothing glints while the party is held.</summary>
    internal void SetGlints()
    {
        if (_floor.Spots.Count == 0) return;
        Stage.Look?.Dressing?.SetGlints(_hold.Held
            ? Array.Empty<string>()
            : _floor.Spots.Where(s => s.IsExamined && CanPlay(s)).Select(s => s.BeatId).ToHashSet());
    }
}
