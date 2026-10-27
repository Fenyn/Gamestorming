using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Rules;

namespace Ungilded.Dev;

/// <summary>Catalog identity, registration failures, and feature-granted action routing.</summary>
public partial class ActionCatalogSpike : SpikeBase
{
    protected override Task RunSpikeAsync(DataManager data)
    {
        RunChecks();
        return Task.CompletedTask;
    }

    private void RunChecks()
    {
        foreach (var definition in SkillActionCatalog.All)
        {
            var action = definition.CreateAction();
            action.ActionName = "Renamed for the catalog check";
            Check($"{definition.Id} survives a display-name change",
                SkillActionCatalog.IdForGrantedAction(action) == definition.Id);
        }

        Check("Treat Condition has one definition",
            SkillActionCatalog.All.Count(d => d.Id == "treat-condition") == 1);
        Check("legacy Sudden Charge survives a display-name change",
            SkillActionCatalog.IdForGrantedAction(new SuddenChargeAction { ActionName = "Renamed" }) == "sudden-charge");
        Check("legacy Demoralize and its host subclass share identity",
            SkillActionCatalog.IdForGrantedAction(new DemoralizeAction()) == "demoralize"
            && SkillActionCatalog.IdForGrantedAction(new BraggartDemoralize()) == "demoralize");

        int constructions = 0;
        var definitionForIndex = SkillActionCatalog.Get("stand")! with
        {
            Factory = () => { constructions++; return new StandAction(); },
        };
        var index = new SkillActionIndex(new[] { definitionForIndex });
        int initialConstructions = constructions;
        var stand = new StandAction { ActionName = "Renamed" };
        for (int i = 0; i < 100; i++) index.IdFor(stand);
        Check("catalog lookups do not construct actions", constructions == initialConstructions);
        CheckRejected("duplicate ID is rejected", () => new SkillActionIndex(
            new[] { definitionForIndex, definitionForIndex }), "Duplicate action catalog ID 'stand'");
        CheckRejected("missing targeting metadata is rejected", () => new SkillActionIndex(
            new[] { definitionForIndex with { Mode = SkillExecutionMode.Tile } }), "targeting range");
        CheckRejected("mismatched explicit identity is rejected", () => new SkillActionIndex(
            new[] { definitionForIndex with { Factory = () => new StandAction { ActionId = "wrong" } } }), "creates 'wrong'");

        var hero = PrologueCast.BuildPlayer();
        var friend = PrologueCast.BuildFriend();
        var charge = hero.Features.GetAllGrantedActions().OfType<SuddenChargeAction>().Single();
        string name = charge.ActionName;
        try
        {
            charge.ActionName = "Renamed charge";
            Check("owned action routing ignores display names",
                ReferenceEquals(SkillActions.ResolveOwnedAction(hero, "sudden-charge"), charge));
            Check("renamed charge keeps its opening-strike preview",
                ForecastBuilder.Ability(hero, friend, charge)?.Deciding?.Ledger.Side == RollSide.Attack);
        }
        finally { charge.ActionName = name; }

        var spellstrike = new ClassAction(ClassActions.All.Single(a => a.Id == "spellstrike"));
        Check("Spellstrike: Ignition uses its stable preview identity",
            ForecastBuilder.Ability(hero, friend, spellstrike)?.Deciding?.Ledger.Side == RollSide.Attack);
        Check("unknown explicit IDs do not fall back to a different action",
            SkillActionCatalog.IdForGrantedAction(new StandAction { ActionId = "unknown" }) == null);
        CheckIdentityPolicy(hero);
        CheckHideEntry();
    }

    private void CheckRejected(string label, Action construct, string diagnostic)
    {
        try { construct(); Check(label, false); }
        catch (InvalidOperationException error) { Check(label, error.Message.Contains(diagnostic)); }
    }
}
