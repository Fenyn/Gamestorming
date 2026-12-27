using System.Linq;
using Godot;
using Ungilded.Look;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// What the party has emptied: an opened chest stands open, and what a body's spots have taken no
/// longer lies by it. Both follow from <see cref="WorldState.PlayedSpots"/>, so a new floor build shows them again.
/// </summary>
public partial class FieldSegment
{
    public bool TakeProp(StringName id) => Stage.Look?.Dressing?.TakeBodyItem(id) == true;

    /// <summary>Show every chest opened this run as emptied, and take what the played spots took from a
    /// body. What the beat <paramref name="keepFor"/> takes stays.</summary>
    public void SetLooted(string keepFor = "")
    {
        foreach (var spot in _spots)
        {
            if (!State.PlayedSpots.Contains((spot.ScreenId, spot.Id))) continue;
            if (spot.Kind == StorySpotKind.Chest) OpenChest(spot);
            else if (spot.BeatId != keepFor)
                foreach (var item in Stage.Look?.Dressing?.BodyItemsTakenBy(spot.BeatId) ?? System.Array.Empty<StringName>()) TakeProp(item);
        }
        SetStays();
        SetGlints();
    }

    private void OpenChest(StorySpot spot)
    {
        Stage.Look?.Dressing?.OpenChest(ChestTile(spot));
    }

    /// <summary>The chest stands on the spot's first tile; the spot may reach over the tile before it.</summary>
    private Vector2I ChestTile(StorySpot spot)
    {
        var tile = Plan.Merged(Plan.Global(spot.ScreenId, Plan.Screens[spot.ScreenId].Spots.First(s => s.Id == spot.Id).Tile));
        return new Vector2I(tile.x, tile.y);
    }
}
