using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e.Core;
using Ungilded.Hazards;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public sealed partial class GodotPresenter3D
{
    /// <summary>The hazards on the board.</summary>
    public HazardBoardView? Hazards { get; set; }

    /// <summary>The board shakes this much when a loud hazard strikes.</summary>
    private const float HazardShake = 0.35f;

    /// <summary>A hazard goes off, up to the moment it strikes.</summary>
    private async Task ShowHazard(BattleEvent evt)
    {
        if (Hazards == null || evt.Extra?.TryGetValue(AbilityEventKeys.Aim, out var aim) != true || aim is not PF2eVec at) return;
        await Delay(Hazards.GoOff(at, evt.Get<List<PF2eVec>>(AbilityEventKeys.Tiles) ?? new()), paced: false);
        if (PF2e.Hazards.HazardKind.Find(evt.Get<string>(AbilityEventKeys.Id))?.Loud == true) Shake?.AddTrauma(HazardShake);
    }
}
