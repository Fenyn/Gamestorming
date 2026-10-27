using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Utilities;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// UNGILDED_SMOKE_DROPPED_SHIELD: the other hero takes a steel shield and lets go of it into the next open square, the
/// way a critical failure against Grease drops it. The run checks the board shows one ground item and saves
/// combat_smoke_dropped_shield.png. The encounter's return of released items gives the shield back after.
/// </summary>
public partial class CombatSmokeSpike
{
    private async Task CaptureDroppedShield(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        var holder = session.Team1.FirstOrDefault(c => !ReferenceEquals(c, hero) && c.Equipment != null && c.Appendages != null) ?? hero;
        var runtime = session.Runtime!;
        using (runtime.Enter())
        {
            if (holder.Equipment.Shield == null) holder.Equipment.SetShieldManager(new ShieldManager(holder, holder.Appendages));
            holder.Equipment.Shield!.SetEquippedShield(new ShieldDefinition
            {
                ItemId = "steel-shield", ItemName = "Steel Shield", Type = ShieldType.Standard, ACBonus = 2, Hardness = 5, MaxHP = 20, Bulk = 1f,
            });
            if (!holder.Appendages.IsOffHandFree) holder.Appendages.FreeOffHand();
            Check($"{holder.Name} holds the shield", holder.Equipment.DrawShield());
            var square = Neighbours(holder.GridPosition).FirstOrDefault(s => session.Grid.GetTile(s) is { IsBlocked: false } && !session.Grid.IsTileOccupied(s));
            var ground = runtime.Weapons.Release(holder, (ItemInstance)holder.Equipment.EquippedShield!, square);
            Check("the shield lies in the next square", ground != null && ground.Position == square && holder.Equipment.EquippedShield == null);
        }
        await WaitSeconds(SettleSeconds);
        Check($"the board shows the dropped shield ({scene.GroundItemCount} item)", scene.GroundItemCount == 1);
        Check("the dropped shield capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
        using (runtime.Enter()) runtime.Weapons.ReturnAll();
        await WaitSeconds(SettleSeconds);
        Check("the board clears when the shield returns", scene.GroundItemCount == 0);
    }

    private static PF2eVec[] Neighbours(PF2eVec at) => new[]
    {
        new PF2eVec(at.x + 1, at.y), new PF2eVec(at.x - 1, at.y), new PF2eVec(at.x, at.y + 1), new PF2eVec(at.x, at.y - 1),
        new PF2eVec(at.x + 1, at.y + 1), new PF2eVec(at.x - 1, at.y - 1), new PF2eVec(at.x + 1, at.y - 1), new PF2eVec(at.x - 1, at.y + 1),
    };
}
