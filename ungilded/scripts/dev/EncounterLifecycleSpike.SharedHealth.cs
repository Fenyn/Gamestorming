using System.Linq;
using System.Threading.Tasks;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Rules;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Spellcasting;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class EncounterLifecycleSpike
{
    private async Task CheckLinkedSpellIsolation(bool healing)
    {
        var grid = BattleGrid.CreateFlat(5, 5);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var owner = PrologueCast.BuildPlayer();
        owner.Health.OverrideMaxHP(100);
        owner.Health.SetCurrentHP(50);
        owner.Actions.RefillActions();
        grid.PlaceCreature(owner, new PF2eVec(2, 2));
        scope.Registry.Register(owner);
        using var link = new EidolonLink(owner, grid, new BattleRunner(scope.Runtime));
        scope.SharedHealth.Register(link);
        using var foreign = new EncounterRuntime();
        var unrelated = MakeTarget();
        var outer = LinkedSpell("linked-effect");
        if (healing) outer.Spell.HealingFormula = new DiceFormula(1, 1, 2);
        else outer.Spell.DamageFormula = new DiceFormula(1, 1, 2);
        var nestedSpell = LinkedSpell("foreign-effect");
        nestedSpell.IsFreeAction = true;
        nestedSpell.ActionCostCount = 0;
        Task<ActionExecutionResult>? nested = null;
        bool started = false;
        void CastForeign(ICharacter caster)
        {
            if (started || !ReferenceEquals(caster, owner)) return;
            started = true;
            using var binding = foreign.Enter();
            // Use the same caster so both global Begin and End notifications must reject the
            // foreign service, rather than relying on caster identity to distinguish the casts.
            nested = nestedSpell.ExecuteWithResultAsync(owner, unrelated);
        }
        scope.Runtime.Events.SpellCasted += CastForeign;
        ActionExecutionResult result;
        try
        {
            result = await outer.ExecuteAreaWithResultAsync(owner, new AreaTargetResult
            {
                AffectedCharacters = new() { owner, link.Eidolon },
            });
        }
        finally { scope.Runtime.Events.SpellCasted -= CastForeign; }
        string effect = healing ? "healing" : "damage";
        Check($"linked {effect} resolves across both bodies", result == ActionExecutionResult.Completed);
        Check($"foreign cast completes inside linked {effect}", nested != null && await nested == ActionExecutionResult.Completed);
        Check($"foreign spell events preserve shared {effect} consolidation", owner.Health.CurrentHP == (healing ? 53 : 47)
            && link.Eidolon.Health.CurrentHP == owner.Health.CurrentHP);
        Check($"foreign spell events preserve linked action costs", owner.Actions.TotalActionsRemaining == 2);
    }

    private void CheckEidolonCompanion()
    {
        var grid = BattleGrid.CreateFlat(5, 5);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var binding = scope.Runtime.Enter();
        var owner = PrologueCast.BuildPlayer();
        grid.PlaceCreature(owner, new PF2eVec(2, 2));
        var enemy = MakeTarget();
        enemy.TeamId = owner.TeamId + 1;
        grid.PlaceCreature(enemy, new PF2eVec(0, 0));
        using var link = new EidolonLink(owner, grid, new BattleRunner(scope.Runtime));
        Check("eidolon is a Core companion that shares HP, actions and MAP",
            PF2e.Companions.CompanionRules.For(link.Eidolon) == link.Companion && link.Companion.IsAttached
            && ReferenceEquals(link.Eidolon.Health, owner.Health) && ReferenceEquals(link.Eidolon.Actions, owner.Actions)
            && ReferenceEquals(link.Eidolon.Combat, owner.Combat));
        EncounterCompanions.StartEncounterWithFixedOrder(scope.Turns, new() { owner, enemy }, new[] { (ICharacter)link.Eidolon });
        var marker = new PF2e.Conditions.ConditionDefinition { Condition = PF2e.Conditions.Condition.OffGuard, DisplayName = "Marked" };
        link.Eidolon.Conditions.AddCondition(marker, duration: 1, durationTypeOverride: PF2e.Conditions.DurationType.TurnEnd);
        Check("Act Together is open on the summoner's turn", link.CanActTogether(null) && link.UseActTogether() && !link.CanActTogether(null));
        scope.Turns.EndTurn();
        Check("eidolon condition ends with the summoner's turn", !link.Eidolon.Conditions.HasCondition(marker));
        scope.Turns.EndTurn();
        Check("Act Together reopens next round", link.CanActTogether(null));
        CheckEidolonUnmanifestsAtZeroHp(owner, link, grid, scope.Turns);
        scope.Turns.EndEncounter();
    }

    /// <summary>Impossible Magic pg. 64: the eidolon unmanifests when the summoner is reduced to 0 HP, and
    /// Manifest Eidolon places it in an open space next to the summoner, where it can take one action.</summary>
    private void CheckEidolonUnmanifestsAtZeroHp(PF2eCharacter owner, EidolonLink link, BattleGrid grid, PF2e.TurnManagement.TurnManager turns)
    {
        int unmanifested = 0, manifested = 0;
        link.Unmanifested += _ => unmanifested++;
        link.Manifested += _ => manifested++;
        var spot = link.Eidolon.GridPosition;
        owner.Health.TakeDamage(new DamageResult { TotalDamage = owner.Health.CurrentHP, DamageType = DamageType.Bludgeoning });
        Check("eidolon unmanifests when the summoner drops to 0 HP", !link.IsManifested && unmanifested == 1
            && link.Companion.EndReason == PF2e.Companions.CompanionEndReason.MasterGone);
        Check("unmanifested eidolon leaves the grid and the registry", grid.GetGroundOccupant(spot) != link.Eidolon
            && !turns.Registry.All.Contains(link.Eidolon));
        Check("unmanifested eidolon keeps the shared HP pool", ReferenceEquals(link.Eidolon.Health, owner.Health)
            && link.Eidolon.Health.CurrentHP == 0);
        Check("Manifest Eidolon is blocked while the summoner is at 0 HP", !link.CanManifest && !link.CanAct);

        owner.Health.Heal(10);
        owner.Actions.RefillActions();
        Check("Manifest Eidolon opens once the summoner has HP", link.CanManifest && link.Manifest() && manifested == 1);
        var pos = link.Eidolon.GridPosition;
        Check("manifested eidolon stands in an open space next to the summoner", grid.GetGroundOccupant(pos) == link.Eidolon
            && System.Math.Max(System.Math.Abs(pos.x - owner.GridPosition.x), System.Math.Abs(pos.y - owner.GridPosition.y)) == 1);
        Check("manifested eidolon is registered and shares HP again", turns.Registry.All.Contains(link.Eidolon)
            && link.IsManifested && ReferenceEquals(link.Eidolon.Health, owner.Health));
        owner.Actions.TryConsumeActions(owner.Actions.BaseActionsRemaining);
        var strike = new ClassAction(ClassActions.All.Single(a => a.Id == "eidolon-strike"));
        Check("manifest leaves one action that only the eidolon can spend",
            owner.Actions.HasActionsFor(1, strike.Traits) && !owner.Actions.HasActionsFor(1, new StrideAction().Traits)
            && !owner.Actions.HasActionsFor(1));
        Check("Manifest Eidolon is blocked while the eidolon is manifested", !link.CanManifest);
    }

    private static SpellCastAction LinkedSpell(string id) => new()
    {
        SpellId = id, ActionName = id, ActionCostCount = 1, CanTargetSelf = true,
        TargetMode = TargetMode.Allies, Traits = new TraitCollection(),
        Spell = new SpellDefinition { SpellLevel = 0, DefenseType = SpellDefenseType.None, DamageType = DamageType.Force },
    };
}
