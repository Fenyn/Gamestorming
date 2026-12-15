using System;
using System.Collections.Generic;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The tiles of a screen its roamers never step on or see across: every exit tile, the tile the
/// party lands on at each climb, jump or leave exit, and every tile of every spot (story, examine
/// and chest). So a roamer cannot chase onto a story spot, an arrival or a chest, and a party that
/// stands on one is out of its sight. <see cref="FieldSegment"/> closes them to its roamers and
/// <c>screen_plan_spike</c> keeps each roamer's wander box clear of them.
/// </summary>
public static class RoamerGround
{
    /// <summary>The barred tiles of <paramref name="screen"/>, in global tiles of <paramref name="plan"/>.</summary>
    public static HashSet<PF2eVec> Barred(FloorPlan plan, string screen)
    {
        var def = plan.Screens[screen];
        var barred = new HashSet<PF2eVec>();
        foreach (var exit in def.Exits) barred.Add(plan.Global(screen, exit.Tile));
        foreach (var link in plan.Links)
            if (link.FromScreen == screen && link.Kind != SegmentLinkKind.Seam)
                barred.Add(plan.ArrivalTile(screen, link.FromExit).Tile);
        foreach (var spot in def.Spots)
            foreach (var tile in SpotTiles(spot)) barred.Add(plan.Global(screen, tile));
        return barred;
    }

    /// <summary>The layout tiles a spot covers, from its north-west tile across its size.</summary>
    public static IEnumerable<PF2eVec> SpotTiles(ScreenSpotData spot)
    {
        for (int y = 0; y < Math.Max(1, spot.Size.y); y++)
            for (int x = 0; x < Math.Max(1, spot.Size.x); x++)
                yield return new PF2eVec(spot.Tile.x + x, spot.Tile.y + y);
    }

    /// <summary>The layout tiles of a roamer's wander box: its home plus or minus its range along x and y.</summary>
    public static IEnumerable<PF2eVec> WanderBox(ScreenRoamerData roamer)
    {
        for (int y = roamer.Tile.y - roamer.Range; y <= roamer.Tile.y + roamer.Range; y++)
            for (int x = roamer.Tile.x - roamer.Range; x <= roamer.Tile.x + roamer.Range; x++)
                yield return new PF2eVec(x, y);
    }
}
