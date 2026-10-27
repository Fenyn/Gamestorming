using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckRogueReactionPresentation()
    {
        foreach (string mode in new[] { "Step", "Stride" })
        {
            var rogue = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "elara", Racket = "mastermind",
                Picks = [new(2, FreeplayOptions.Class, "clever-gambit")] }, 2);
            var foe = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "player" }, 2);
            foe.TeamId = 2; foe.Health.GrantTempHP(1000);
            var session = new CombatSession();
            var events = new List<BattleEvent>(); var prompts = new List<string>();
            var origin = new PF2eVec(2, 2); var end = new PF2eVec(2, mode == "Step" ? 3 : 5);
            try
            {
                session.Setup(new CombatSetup { GridWidth = 8, GridHeight = 8,
                    Party = new() { (rogue, origin) }, Enemies = new() { (foe, new PF2eVec(3, 2)) } });
                session.SetPresenter(evt => { events.Add(evt); return Task.CompletedTask; });
                session.ReactionPromptHandler = prompt =>
                {
                    prompts.Add(prompt.Title);
                    int pick = prompt.Options.ToList().IndexOf(mode);
                    if (pick >= 0) { prompts.Add(mode); prompt.Choice.Index = pick; }
                    return Task.FromResult(true);
                };
                session.PlayerActions.ForcedMovementDestinationChooser = (_, _, tiles) =>
                    Task.FromResult<PF2eVec?>(tiles.Contains(end) ? end : null);
                session.Run(() => RecallKnowledgeAction.NotifyKnowledgeResolved(rogue, foe, DegreeOfSuccess.Success));
                session.Runtime!.Random.EnqueueD20(20);
                Check($"Clever Gambit {mode}: native Strike completes through the session",
                    await session.PlayerActions.ExecuteStrike(rogue, foe) == ActionExecutionResult.Completed);
                Check($"Clever Gambit {mode}: host prompts and spends only the reaction", prompts.Contains(mode)
                    && rogue.GridPosition == end && rogue.Actions.TotalActionsRemaining == 2 && !rogue.Actions.ReactionAvailable);
                var steps = events.Where(evt => evt.Type == BattleEventType.MovementStep).ToArray();
                Check($"Clever Gambit {mode}: presents the attacker's complete path", steps.Length > 0
                    && steps.All(evt => evt.Source == rogue) && steps[0].Path[0] == origin && steps[^1].Path[^1] == end);
                Check($"Clever Gambit {mode}: movement follows damage", events.FindIndex(evt => evt.Type == BattleEventType.DamageDealt) >= 0
                    && events.FindIndex(evt => evt.Type == BattleEventType.MovementStarted) > events.FindIndex(evt => evt.Type == BattleEventType.DamageDealt));
            }
            finally { session.Teardown(); }
        }
    }
}
