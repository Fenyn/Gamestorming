using System.Linq;
using Godot;
using Ungilded.Look;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// What the party has emptied: an opened chest stands open, and a searched body has nothing left by
/// it. Both follow from <see cref="WorldState.PlayedSpots"/>, so a new floor build shows them again.
/// </summary>
public partial class FieldSegment
{
    public bool TakeProp(StringName id) => Stage.Look?.Dressing?.TakeBodyItem(id) == true;

    /// <summary>Show every chest opened and every body searched this run as emptied. A body is
    /// searched once a story spot of its screen has played. The body on <paramref name="keepBodyOf"/>
    /// keeps its items.</summary>
    public void SetLooted(string keepBodyOf = "")
    {
        foreach (var spot in _spots)
        {
            if (!State.PlayedSpots.Contains((spot.ScreenId, spot.Id))) continue;
            if (spot.Kind == StorySpotKind.Chest) OpenChest(spot);
            else if (spot.ScreenId != keepBodyOf && Plan.Screens[spot.ScreenId].Props.Any(p => p.Kind == PropKind.Skeleton))
                foreach (var item in Stage.Look?.Dressing?.BodyItemIds ?? System.Array.Empty<StringName>()) TakeProp(item);
        }
    }

    private void OpenChest(StorySpot spot)
    {
        var tile = Plan.Merged(GridSpace.WorldToGrid(spot.GlobalPosition));
        Stage.Look?.Dressing?.OpenChest(new Vector2I(tile.x, tile.y));
    }
}
