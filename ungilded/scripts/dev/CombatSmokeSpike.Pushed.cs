using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>A unit another creature pushes slides in the pose and facing it had. One that Steps walks and turns.</summary>
public partial class CombatSmokeSpike
{
    private async Task CheckPushed(CombatScene scene, ICharacter unit)
    {
        var visual = scene.UnitVisual(unit)!;
        var facing = visual.Facing;
        var (walked, turned, moved) = await Slide(scene, unit, forced: true);
        Check($"push: {unit.Name} slides with no walk and no turn", moved && !walked && !turned);
        (walked, turned, moved) = await Slide(scene, unit, forced: false);
        Check($"push: {unit.Name} still walks and turns on a Step", moved && walked && turned);
        visual.Facing = facing;
    }

    /// <summary>Show a move of one square away from the unit's facing, then put it back.</summary>
    private async Task<(bool Walked, bool Turned, bool Moved)> Slide(CombatScene scene, ICharacter unit, bool forced)
    {
        var visual = scene.UnitVisual(unit)!;
        var facing = visual.Facing;
        var start = visual.Position;
        var from = unit.GridPosition;
        var to = new PF2eVec(from.x + (facing.X > 0 ? -1 : 1), from.y);
        var evt = new BattleEvent { Type = BattleEventType.MovementStarted, Source = unit, Path = new List<PF2eVec> { from, to } };
        if (forced) evt.Set(BattleEventKeys.ForcedMove, true);
        var move = scene.PresentProbe(evt);
        bool walked = visual.Walking;
        while (!move.IsCompleted)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            walked |= visual.Walking;
        }
        await move;
        bool moved = visual.Position.DistanceTo(start) > 0.5f, turned = visual.Facing != facing;
        await scene.PresentProbe(new BattleEvent { Type = BattleEventType.MovementCompleted, Source = unit });
        return (walked, turned, moved);
    }
}
