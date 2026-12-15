using System.Linq;
using System.Threading.Tasks;
using PF2e.Core;
using Ungilded.Combat;

namespace Ungilded.Dev;

/// <summary>
/// The rescued Player picks up his dropped sword and shield on his own turn: each Pick Up is one
/// Interact that costs 1 action and takes one item back in hand, the main hand first; the chip stays
/// while an item lies on the floor and goes with the last.
/// </summary>
public partial class FieldRoamSpike
{
    private bool _risenChecked;
    private string _pickUps = "";
    private bool _pickUpsOk;

    private async Task CheckPickUps(CombatSession session, ICharacter player)
    {
        using var entered = session.Runtime!.Enter();
        var exec = session.PlayerActions;
        int Lying() => session.Runtime!.DroppedItems.Lying().Count(l => ReferenceEquals(l.Owner, player));
        bool Offered() => session.Query(() => exec.GetSkillEntries(player).Any(e => e.ActionId == PickUpId));
        int items = Lying();
        int actions = player.Actions!.TotalActionsRemaining;

        await exec.ExecuteSelfSkill(player, PickUpId);
        int afterFirst = Lying();
        bool sword = player.Equipment.MainHandWeapon != null;
        int actionsFirst = player.Actions.TotalActionsRemaining;
        bool offeredAfterFirst = Offered();

        await exec.ExecuteSelfSkill(player, PickUpId);
        int afterSecond = Lying();
        int actionsSecond = player.Actions.TotalActionsRemaining;
        bool shield = player.Equipment.IsShieldInHand;

        _pickUps = $"{items} items; first: {afterFirst} left, sword in hand {sword}, actions {actions} → {actionsFirst}, chip {offeredAfterFirst}; "
            + $"second: {afterSecond} left, shield in hand {shield}, actions → {actionsSecond}, chip {Offered()}";
        _pickUpsOk = items == 2 && afterFirst == 1 && sword && actionsFirst == actions - 1 && offeredAfterFirst
            && afterSecond == 0 && shield && actionsSecond == actions - 2 && !Offered();
    }
}
