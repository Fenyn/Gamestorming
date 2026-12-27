using System.Collections.Generic;
using System.Linq;
using Ungilded.Look;
using Godot;

namespace Ungilded.Combat;

/// <summary>Torches a host hangs on its boards by hand, on top of the ones the dressing places, and
/// the free-standing braziers of the setup (<see cref="CombatSetup.Braziers"/>). Each torch lights the
/// rules from the floor tile in front of its wall, as every dressing torch does; each brazier lights
/// them from its own tile.</summary>
public partial class CombatScene
{
    /// <summary>Hand-placed torches for the boards built from now on: wall tile and face in board
    /// tiles. The dressing's own torches keep their rules everywhere except the floor tile in front of
    /// each of these. Null or empty leaves every torch to the dressing.</summary>
    public IReadOnlyList<AuthoredTorch>? BoardTorches { get; set; }

    /// <summary>No torch or brazier burns on the boards built from now on: the carried lantern lights
    /// them. The rules keep every torch's light.</summary>
    public bool LanternOnly { get; set; }

    /// <summary>Hand the board torches and the setup's braziers to the terrain before it builds.</summary>
    private void ApplyBoardTorches(CombatSetup setup)
    {
        var torches = BoardTorches is { Count: > 0 } list ? list : null;
        _terrain.FieldTorches = torches;
        _terrain.LookId = setup.LookId;
        _terrain.DayShare = setup.DayShare;
        _terrain.CutsTrees = setup.KeepsBoardClear;
        _terrain.UsedFinds = setup.UsedFinds;
        _terrain.TorchMode = LanternOnly ? TorchMode.RulesOnly : TorchMode.All;
        _terrain.FieldAuthoredRooms = torches?.Select(t => new Rect2I(t.Tile + t.Normal, Vector2I.One)).ToList();
        _terrain.FieldProps = setup.Braziers.Count > 0
            ? setup.Braziers.Select(t => new PropSite(new Vector2I(t.x, t.y), PropKind.Brazier, ClimbSite.NoWall)).ToList()
            : null;
    }
}
