using System.Linq;
using System.Threading.Tasks;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Grid;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Tutorial;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Hide in the command menu: listed under Defend only while Core allows it (cover or
/// concealment from an observer), with its Stealth facts on the hover, and refused by a tutorial
/// command restriction that does not name it.</summary>
public partial class ActionCatalogSpike
{
    private void CheckHideEntry()
    {
        var grid = BattleGrid.CreateFlat(8, 8);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var binding = scope.Runtime.Enter();
        var hero = PrologueCast.BuildPlayer();
        var foe = PrologueCast.BuildFriend();
        foe.TeamId = hero.TeamId + 1;
        grid.PlaceCreature(hero, new PF2eVec(1, 1));
        grid.PlaceCreature(foe, new PF2eVec(5, 1));
        scope.Registry.Register(hero);
        scope.Registry.Register(foe);
        hero.Actions.RefillActions();
        var movement = new MovementActions(grid, new BattleEventEmitter(new BattleRunner(scope.Runtime)));
        var skills = new SkillActions(grid, new BattleEventEmitter(new BattleRunner(scope.Runtime)), movement);

        Check("Hide is not offered without cover or concealment", skills.GetSkillEntries(hero).All(e => e.ActionId != "hide"));

        hero.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Concealed));
        var hide = skills.GetSkillEntries(hero).FirstOrDefault(e => e.ActionId == "hide");
        Check("Hide is offered under Defend while concealed from an observer",
            hide != null && hide.Group == ActionMenuGroup.Abilities && hide.Castable && hide.ActionCost == 1);
        Check("Hide's hover names the Stealth bonus and the observer",
            hide != null && hide.Description.Contains("Stealth +") && hide.Description.Contains($"{foe.Name}: concealed"));

        var hooks = new TutorialHooks();
        hooks.RestrictCommands("Skills", "Recall Knowledge", "Back");
        Check("a tutorial command restriction refuses Hide", !hooks.IsCommandAllowed(hide?.Name ?? "Hide"));
        hooks.ClearCommandRestriction();
        Check("Hide is allowed without a restriction", hooks.IsCommandAllowed(hide?.Name ?? "Hide"));
    }
}
