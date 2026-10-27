using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckUnderhandedAssault()
    {
        foreach (bool cover in new[] { true, false })
        {
            using var arena = new Arena();
            var rogue = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "elara",
                Picks = [new(2, FreeplayOptions.Class, "underhanded-assault")] }, 2);
            arena.Register(rogue); arena.Grid.PlaceCreature(rogue, new PF2eVec(0, 1));
            Check("Underhanded Assault excludes foes without an adjacent ally", !arena.Executor.GetSkillTargets(rogue, "underhanded-assault").Tiles.Contains(arena.Target.GridPosition));
            arena.Grid.MoveCreature(arena.Actor, new PF2eVec(4, 1));
            arena.Runtime.Spatial.GetTileCover = (_, _, _) => cover ? CoverLevel.Standard : CoverLevel.None;
            Check("Underhanded Assault targets an observing foe within Sneak distance", arena.Executor.GetSkillEntries(rogue)
                .Any(entry => entry.ActionId == "underhanded-assault" && entry.Castable));
            Task<PF2eVec?> Choose(ICharacter _, ICharacter __, IReadOnlyList<PF2eVec> tiles)
                => Task.FromResult<PF2eVec?>(tiles.Contains(new PF2eVec(2, 1)) ? new PF2eVec(2, 1) : null);
            arena.Runtime.Choices.DestinationRequested += Choose;
            var strikes = new List<ResolvedStrikeEvent>(); void Observe(ResolvedStrikeEvent evt) { if (evt.Attacker == rogue) strikes.Add(evt); }
            arena.Runtime.Events.StrikeResolved += Observe;
            try
            {
                arena.Runtime.Random.EnqueueD20(20, 20);
                Check($"Underhanded Assault cover {cover}: native command completes", await arena.Executor.ExecuteSkillAction(rogue, "underhanded-assault",
                    arena.Target.GridPosition) == ActionExecutionResult.Completed && rogue.GridPosition == new PF2eVec(2, 1) && rogue.Actions.TotalActionsRemaining == 1);
                Check($"Underhanded Assault cover {cover}: follow-up follows Sneak rules", strikes.Count == (cover ? 1 : 0)
                    && rogue.Combat.AttacksMadeThisTurn == (cover ? 1 : 0));
                var steps = arena.Events.Where(evt => evt.Type == BattleEventType.MovementStep && evt.Source == rogue).ToArray();
                Check($"Underhanded Assault cover {cover}: host presents each path step once", steps.Length == 2
                    && steps[0].Path[0] == new PF2eVec(0, 1) && steps[^1].Path[^1] == new PF2eVec(2, 1));
                if (cover) Check("Underhanded Assault retains native Sneak Attack damage", strikes.Single().Context.DamageResult.BonusDamageEntries
                    .Any(entry => entry.Type == DamageType.Precision && entry.Source.StartsWith("Sneak Attack")));
                Check($"Underhanded Assault cover {cover}: host presents the follow-up attack once", arena.Events.Count(evt => evt.Type == BattleEventType.AttackRolled
                    && evt.Source == rogue && evt.Target == arena.Target) == (cover ? 1 : 0));
                if (cover) Check("Underhanded Assault presents its attack after movement", arena.Events.FindIndex(evt => evt.Type == BattleEventType.AttackRolled)
                    > arena.Events.FindIndex(evt => evt.Type == BattleEventType.MovementCompleted));
            }
            finally { arena.Runtime.Choices.DestinationRequested -= Choose; arena.Runtime.Events.StrikeResolved -= Observe; }
        }
        using var basic = new Arena();
        Task<PF2eVec?> Destination(ICharacter _, ICharacter __, IReadOnlyList<PF2eVec> ___) => Task.FromResult<PF2eVec?>(new PF2eVec(1, 2));
        basic.Runtime.Choices.DestinationRequested += Destination;
        try { Check("Basic Sneak executes as a native self command", await basic.Executor.ExecuteSelfSkill(basic.Actor, "sneak") == ActionExecutionResult.Completed
            && basic.Actor.GridPosition == new PF2eVec(1, 2) && basic.Actor.Actions.TotalActionsRemaining == 2); }
        finally { basic.Runtime.Choices.DestinationRequested -= Destination; }
    }
}
