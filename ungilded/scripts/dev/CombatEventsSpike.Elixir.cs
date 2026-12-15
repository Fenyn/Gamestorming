using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Equipment;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>A carried elixir is an Items entry the hero drinks at once: the drink completes through
/// the session, spends the elixir, and presents one heal after the action.</summary>
public partial class CombatEventsSpike
{
    private async Task CheckElixir()
    {
        var hero = Fighter();
        hero.Health.SetCurrentHP(5);
        hero.Equipment.Consumables.Add(AlchemicalItems.ElixirOfLifeMinorId, 1, ConsumableLifetime.Permanent);
        string id = ElixirActions.IdFor(AlchemicalItems.ElixirOfLifeMinorId);
        var fight = await Fight.Start(Setup(hero, (Foe(), new PF2eVec(8, 6))));
        try
        {
            if (!Ensure("Elixir: the hero's turn starts", fight.Started)) return;
            var entry = fight.Actions.GetSkillEntries(hero).FirstOrDefault(e => e.ActionId == id);
            Check($"Elixir: the carried elixir is an Items entry the hero can use now ({entry?.Name}, {entry?.BadgeText})",
                entry is { Group: ActionMenuGroup.Items, Castable: true, BadgeText: "[x1]", ActionCost: 1 });
            Check("Elixir: the entry is a self action", PlayerActionExecutor.IsSelfSkill(id));
            var result = await fight.Actions.ExecuteSelfSkill(hero, id);
            Check("Elixir: the drink completes through the session", result == ActionExecutionResult.Completed);
            var healed = fight.Outcomes.OfType<HealingOutcome>().ToList();
            Check($"Elixir: one healing outcome and the hero is above 5 HP ({hero.Health.CurrentHP})", healed.Count == 1 && hero.Health.CurrentHP > 5);
            Check("Elixir: the elixir is spent", hero.Equipment.Consumables.GetCount(AlchemicalItems.ElixirOfLifeMinorId) == 0);
            Check("Elixir: no entry is left for the spent elixir", fight.Actions.GetSkillEntries(hero).All(e => e.ActionId != id));
            Check($"Elixir: the action, then one heal ({fight.Order()})", fight.Order() == "Use,Heal");
            CheckOnce("Elixir", fight);
        }
        finally { await fight.End(); }
    }
}
