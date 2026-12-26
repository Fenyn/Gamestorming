using System.Collections.Generic;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Grid;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>Swim up through deep water, offered to a creature that is in it. Swimming across is an ordinary move.</summary>
internal sealed partial class GrantedActions
{
    private static readonly SwimUpAction SwimUp = new();

    private static IEnumerable<Offer> WaterOffers(ICharacter actor)
    {
        if (!SwimRules.IsSwimming(actor)) yield break;
        string air = DeepWaterRules.AirLeft(actor) is { } rounds ? $" {rounds} rounds of air left." : "";
        yield return new Offer($"{Prefix}swim-up", SwimUp.ActionName, SwimUp, Targeting.Self)
        {
            Group = ActionMenuGroup.Skills, Pinned = true, Description = SwimUp.Description + air,
            Blocked = () => Validation(SwimUp, actor),
            Run = (_, _) => SwimUp.ExecuteWithResultAsync(actor),
        };
    }
}
