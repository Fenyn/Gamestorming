using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;
using PF2e.TurnManagement;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private async Task CheckClericAlliedSaveBatch(BattleGrid grid)
    {
        foreach (bool burden in new[] { false, true })
        {
            var build = new FreeplayBuild { HeroId = "tharr", Doctrine = burden ? "cloistered-cleric" : "warpriest",
                DoctrineDomain = "truth", Picks = burden ? [new(4, FreeplayOptions.Class, "expanded-domain-initiate-repose")]
                    : [new(6, FreeplayOptions.Class, "divine-rebuttal")] };
            var hero = PresetCharacters.BuildFreeplay(build, 6); var source = Caster(); source.TeamId = 2;
            source.Health.OverrideMaxHP(1000); source.Health.SetCurrentHP(1000); var ally = Caster();
            var spell = burden ? SpellCatalog.Create("fear") : DivineSpellCatalog.Harm(); source.Spellcasting.LeveledSpells.Add(spell);
            grid.PlaceCreature(hero, new(1, 2)); grid.PlaceCreature(source, new(2, 2)); grid.PlaceCreature(ally, new(3, 2));
            foreach (var actor in new[] { hero, source, ally }) _runtime.World.Registry.Register(actor);
            var previousTurns = _runtime.World.Turns; var turns = new TurnManager(_runtime, _runtime.World.Registry); _runtime.World.Turns = turns;
            var previousControl = _runtime.Reactions.IsPlayerControlled; var previousPolicy = _runtime.Reactions.PlayerReactionPolicy;
            _runtime.Reactions.IsPlayerControlled = actor => actor == hero;
            int prompts = 0, strikes = 0;
            _runtime.Reactions.PlayerReactionPolicy = prompt => { prompts++; return Task.FromResult(true); };
            void Observe(ResolvedStrikeEvent strike) { if (strike.Attacker == hero && strike.Context?.SourceAction.ActionId == "divine-rebuttal") strikes++; }
            _runtime.Events.StrikeResolved += Observe;
            var save = new AlliedSaveProbe(); ally.RuleEvents.Subscribe<SavingThrowContext>(save);
            var runner = new BattleRunner(_runtime); runner.SetPresenter(_ => Task.CompletedTask);
            var spells = new SpellActions(grid, new BattleEventEmitter(runner), _ => spell);
            try
            {
                turns.StartEncounterWithFixedOrder(new() { hero, source, ally }); turns.AdvanceTurn();
                int focus = hero.Spellcasting.CurrentFocusPoints;
                _runtime.Random.EnqueueD20(burden ? 1 : 20, 10); _runtime.Random.EnqueueDie(3, 3, 3);
                Check($"Hosted {(burden ? "Share Burden" : "Divine Rebuttal")} resolves through the native save reaction dispatcher",
                    await spells.ExecuteCast(source, spell.SpellId, burden ? -1 : 0, ally.GridPosition) == ActionExecutionResult.Completed
                    && prompts == 1 && !hero.Actions.ReactionAvailable && hero.Actions.TotalActionsRemaining == 3);
                if (burden)
                    Check("Share Burden improves one rolled save and gives both recipients its fear result", hero.Spellcasting.CurrentFocusPoints == focus - 1
                        && hero.Conditions.GetConditionValue(ConditionDatabase.Instance.Frightened) == 2
                        && ally.Conditions.GetConditionValue(ConditionDatabase.Instance.Frightened) == 2
                        && !hero.Conditions.HasCondition(Condition.Fleeing) && !ally.Conditions.HasCondition(Condition.Fleeing));
                else
                    Check("Divine Rebuttal emits its reaction Strike and protects the triggering allied save", strikes == 1 && save.Bonus == 3
                        && hero.Spellcasting.CurrentFocusPoints == focus);
            }
            finally
            {
                _runtime.Events.StrikeResolved -= Observe; ally.RuleEvents.Unsubscribe<SavingThrowContext>(save);
                _runtime.Reactions.IsPlayerControlled = previousControl; _runtime.Reactions.PlayerReactionPolicy = previousPolicy;
                turns.EndEncounter(); _runtime.World.Turns = previousTurns; hero.Features.RevokeAll(); _runtime.Random.ClearAllOverrides();
                foreach (var actor in new[] { hero, source, ally }) { grid.RemoveCreature(actor); _runtime.World.Registry.Unregister(actor); }
            }
        }
    }
    private sealed class AlliedSaveProbe : IRuleEventHandler<SavingThrowContext>
    {
        public int Bonus;
        public void HandleEvent(SavingThrowContext context) => Bonus = context.Modifiers.Total;
    }
}
