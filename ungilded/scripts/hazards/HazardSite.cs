using PF2e.Hazards;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Hazards;

/// <summary>A hazard as it stands in a room.</summary>
/// <param name="Toward">The way to the wall or the tree it works from, or zero.</param>
/// <param name="Reach">Squares to that wall.</param>
/// <param name="WentOff">It is spent because it went off, not because someone disabled it.</param>
public sealed record HazardSite(RoomHazard Hazard, PF2eVec Toward, int Reach, bool WentOff);
