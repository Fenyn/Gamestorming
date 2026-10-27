using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckCompletedRogueRange()
    {
        Check("All thirteen rogue level-six source feats have Core implementations", RogueFeatCatalog.Definitions.Count(row => row.Level == 6) == 13);
        Check("All forty-six rogue source feats through level six are roster options", FreeplayOptions.All.Count(option => option.Slot == FreeplayOptions.Class
            && option.Level <= 6 && option.Heroes.Contains("elara")) == 46);
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("stellas-stab-and-snag"));
            arena.Actor.Stats.BaseSpeedInFeet = 25; arena.Actor.Equipment.StowOffHand(); arena.Actor.Equipment.StowShield(arena.Actor);
            arena.Actor.Stats.BaseSpeedInFeet += 25 - StatsCalculator.GetEffectiveSpeed(arena.Actor);
            arena.Actor.Equipment.MainHandWeapon.WeaponDef.DamageType = DamageType.Piercing;
            arena.Actor.Skills.SetProficiency(Skill.Thievery, ProficiencyLevel.Expert); arena.Grid.MoveCreature(arena.Target, new(4, 1)); arena.Target.Health.GrantTempHP(1000);
            var token = new ItemInstance(new MiscItemDefinition { ItemId = "test-token", ItemName = "Token", Bulk = 0 }); CarriedItemRules.Add(arena.Target, token);
            int selections = 0;
            Task<PF2e.Vector2Int?> Choose(ICharacter _, ICharacter __, IReadOnlyList<PF2e.Vector2Int> options)
            {
                var next = ++selections == 1 ? new PF2e.Vector2Int(3, 1) : new PF2e.Vector2Int(3, 4);
                Check($"Stella's selection {selections} is within the remaining Speed budget ({StatsCalculator.GetEffectiveSpeed(arena.Actor)} ft)", options.Contains(next));
                return Task.FromResult<PF2e.Vector2Int?>(next);
            }
            arena.Runtime.Choices.DestinationRequested += Choose;
            try
            {
                arena.Runtime.Random.EnqueueD20(20, 20);
                Check("Stella's native requirements permit this hosted target", new StellasStabAndSnagAction().CanPerform(arena.Actor, arena.Target));
                Check("Stella's Stab and Snag resolves through the hosted command", await arena.Executor.ExecuteSkillAction(arena.Actor, "stellas-stab-and-snag", arena.Target.GridPosition) == ActionExecutionResult.Completed);
                Check("Stella's activity moves before and after the Strike for two actions", arena.Actor.GridPosition == new PF2e.Vector2Int(3, 4)
                    && arena.Actor.Actions.TotalActionsRemaining == 1 && arena.Actor.Combat.AttacksMadeThisTurn == 1);
                Check("Stella's activity transfers its chosen item", arena.Actor.Appendages.FindSlotWithItem(token) != null);
                int damage = arena.Events.FindIndex(evt => evt.Type == BattleEventType.DamageDealt);
                var moves = arena.Events.Select((evt, index) => (evt, index)).Where(entry => entry.evt.Type == BattleEventType.MovementStarted).ToArray();
                Check("Stella's movement surrounds damage in the host presentation", moves.Length == 2 && moves[0].index < damage && moves[1].index > damage);
            }
            finally { arena.Runtime.Choices.DestinationRequested -= Choose; }
        }
        var dancer = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "elara" }, 6);
        var attacker = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "player" }, 6); attacker.TeamId = 2;
        dancer.Features.GrantFeature(new MasqueradeOfSeasonsFeature()); dancer.Features.GrantFeature(new PirouetteFeature());
        var session = new CombatSession(); var events = new List<BattleEvent>(); var prompts = new List<string>();
        try
        {
            session.Setup(new CombatSetup { GridWidth = 8, GridHeight = 8,
                Party = new() { (dancer, new PF2e.Vector2Int(3, 2)) }, Enemies = new() { (attacker, new PF2e.Vector2Int(4, 2)) } });
            session.SetPresenter(evt => { events.Add(evt); return Task.CompletedTask; });
            session.ReactionPromptHandler = prompt => { prompts.Add(prompt.ReactionName); return Task.FromResult(true); };
            session.PlayerActions.ForcedMovementDestinationChooser = (_, _, tiles) => Task.FromResult<PF2e.Vector2Int?>(tiles.Contains(new(3, 3)) ? new(3, 3) : null);
            session.Runtime!.EnterStance(dancer, MasqueradeOfSeasonsFeature.Id);
            int roll = session.Query(() => StatsCalculator.CalculateAC(dancer) - WeaponAttackCalculator.CalculateAttackBonus(attacker, attacker.Equipment.MainHandWeapon));
            session.Runtime!.Random.EnqueueD20(roll);
            Check("Pirouette resolves during a hosted Strike", await session.PlayerActions.ExecuteStrike(attacker, dancer) == ActionExecutionResult.Completed);
            Check("Pirouette prompts before the roll and spends only a reaction", prompts.Contains("Pirouette")
                && !dancer.Actions.ReactionAvailable && dancer.Actions.TotalActionsRemaining == 3);
            Check("Pirouette moves the defender after the miss", dancer.GridPosition == new PF2e.Vector2Int(3, 3));
        }
        finally { session.Teardown(); }
    }
}
