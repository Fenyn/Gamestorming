using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using Ungilded.Combat;
using Ungilded.Data;
using Ungilded.Rules;

namespace Ungilded.Dev;

/// <summary>Host checks for the action identity policy in engineering/action-identity.md.</summary>
public partial class ActionCatalogSpike
{
    /// <summary>Catalog IDs that intentionally differ from the Core default identity of their action type.</summary>
    private static readonly string[] HostIdOverrides = { "quick-vial" };

    private void CheckIdentityPolicy(ICharacter hero)
    {
        foreach (var definition in SkillActionCatalog.All)
        {
            var action = definition.CreateAction();
            action.ActionName = "Renamed for the identity check";
            Check($"{definition.Id} cooldown key survives a display-name change", action.CooldownKey == definition.Id);

            var prototype = definition.Factory();
            if (string.IsNullOrEmpty(prototype.ActionId)
                && ActionIdentity.TryGetStableId(prototype, out string coreId)
                && !HostIdOverrides.Contains(definition.Id))
                Check($"{definition.Id} matches the Core identity of {prototype.GetType().Name}", coreId == definition.Id);
        }

        var charge = SkillActionCatalog.Get("sudden-charge")!.CreateAction();
        hero.CooldownTracker.ConsumeUse("sudden_charge");
        charge.ActionName = "Renamed charge";
        Check("legacy snake_case use keys reach the renamed action",
            !hero.CooldownTracker.HasUsesRemaining(charge.CooldownKey, 1, 0));
        hero.CooldownTracker.ClearAll();

        Check("action detail ID ignores display names",
            ActionDetails.ForAction(new LungeAction { ActionName = "Renamed lunge" }).Id == "lunge");

        var shove = SkillActionCatalog.Get("shove")!.CreateAction();
        shove.ActionName = "Push";
        shove.Traits = null;
        var stand = SkillActionCatalog.Get("stand")!.CreateAction();
        var state = WayfarerFeature.State(hero);
        bool finisherUsed = state.FinisherUsed;
        try
        {
            state.FinisherUsed = true;
            Check("finisher lock finds a renamed Shove by identity", ClassAction.Restriction(hero, shove) != null);
            Check("finisher lock ignores non-attack actions", ClassAction.Restriction(hero, stand) == null);
        }
        finally { state.FinisherUsed = finisherUsed; }
    }
}
