using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Destination-picker forecast (torch run): the first hero gains Skirmish Strike, stands two squares from a
/// rat, picks the action from the menu and clicks the rat. While the Step picker is open, hovering each Step
/// square shows Core's forecast of the Strike from that square. The click on the last hovered square makes
/// that Strike, with the bonus the forecast showed. The hero goes back to its square afterwards.
/// </summary>
public partial class CombatSmokeSpike
{
    private async Task CaptureSkirmishSquare(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        var exec = session.PlayerActions;
        var controller = scene.Controller!;
        var grid = session.Grid;
        if (hero.Features.GetAllGrantedActions().OfType<SkirmishStrikeAction>().FirstOrDefault() == null)
            session.Run(() => hero.Features.GrantFeature(RogueFeatCatalog.Create("skirmish-strike")));
        var action = hero.Features.GetAllGrantedActions().OfType<SkirmishStrikeAction>().First();

        var home = hero.GridPosition;
        ICharacter? rat = null;
        foreach (var candidate in session.Team2.Where(r => r.Health?.IsAlive == true))
        {
            foreach (var offset in new[] { new PF2eVec(2, 0), new PF2eVec(-2, 0), new PF2eVec(0, 2), new PF2eVec(0, -2) })
            {
                var stand = candidate.GridPosition + offset;
                if (grid.GetTile(stand) is not { IsBlocked: false } || grid.GetGroundOccupant(stand) != null) continue;
                grid.MoveCreature(hero, stand);
                if (exec.GetAbilityTargetPreview(hero, "skirmish-strike", candidate.GridPosition) != null) { rat = candidate; break; }
                grid.MoveCreature(hero, home);
            }
            if (rat != null) break;
        }
        Check("the hero can stand two squares from a rat for Skirmish Strike", rat != null);
        if (rat == null) return;
        scene.SnapUnitVisual(hero);

        var prompts = session.ReactionPromptHandler;
        session.ReactionPromptHandler = _ => Task.FromResult(true);
        controller.AttackPreviewChanged -= NoteForecast;
        controller.AttackPreviewChanged += NoteForecast;
        StrikeContext? strike = null;
        void Record(PF2e.Events.ResolvedStrikeEvent e) => strike ??= ReferenceEquals(e.Attacker, hero) ? e.Context : null;
        var runtime = session.Runtime!;
        runtime.Events.StrikeResolved += Record;
        try
        {
            int actions = hero.Actions?.TotalActionsRemaining ?? 0;
            controller.BeginSkill("skirmish-strike");
            await WaitSeconds(PollSeconds);
            controller.TileClicked(rat.GridPosition);
            await WaitFor(() => controller.Mode == PlayerTurnMode.SelectingFeatDestination);
            Check($"Skirmish Strike opens the Step picker ({controller.Mode})", controller.Mode == PlayerTurnMode.SelectingFeatDestination);
            if (controller.Mode != PlayerTurnMode.SelectingFeatDestination) return;

            var squares = session.Query(() => grid.GetNeighbors(hero.GridPosition)
                .Where(square => AreaCalculator.GetPF2eDistance(square, hero.TileWidth, rat.GridPosition, rat.TileWidth) == 1
                    && action.OpeningStrikeFrom(hero, rat, square) != null).ToList());
            Check($"the hero has a Step square next to {rat.Name} ({squares.Count})", squares.Count > 0);
            Forecast? shown = null;
            PF2eVec picked = default;
            foreach (var square in squares)
            {
                _lastForecast = null;
                scene.HoverTile(square);
                await WaitSeconds(PollSeconds);
                shown = _lastForecast;
                picked = square;
                var core = session.Query(() => CombatPreviewCalculator.CalculateOpeningStrikePreview(hero, rat, action, square));
                var mods = ForecastProbe.Mods(shown?.Deciding);
                string chips = string.Join(", ", ForecastProbe.ModTexts(mods));
                GD.Print($"[CombatSmoke] Skirmish Strike hover ({square.x},{square.y}): {ForecastProbe.Describe(shown)} | {chips}");
                Check($"hovering Step square ({square.x},{square.y}) shows the Strike from it ({chips})",
                    shown != null && core != null && shown.Deciding?.RollBonus == core.TotalAttackBonus
                    && mods.Count == core.AttackModifiers.Count + core.DefenseModifiers.Count);
            }
            Check($"the forecast does not move the hero ({hero.GridPosition.x},{hero.GridPosition.y})", hero.GridPosition != picked);
            if (path.Length > 0 && shown != null) await SaveForecast(path, "Skirmish Strike square");

            runtime.Random.EnqueueD20(1);
            controller.TileClicked(picked);
            await WaitFor(() => !controller.Busy && (hero.Actions?.TotalActionsRemaining ?? 0) < actions);
            Check($"the click Steps to the hovered square ({hero.GridPosition.x},{hero.GridPosition.y})", hero.GridPosition == picked);
            Check($"the Strike uses the bonus the hover showed ({shown?.Deciding?.RollBonus} vs {strike?.EffectiveBonus})",
                strike != null && shown?.Deciding != null && strike.EffectiveBonus == shown.Deciding.RollBonus);
        }
        finally
        {
            runtime.Events.StrikeResolved -= Record;
            runtime.Random.ClearAllOverrides();
            session.ReactionPromptHandler = prompts;
            if (controller.Mode == PlayerTurnMode.SelectingFeatDestination) controller.Cancel();
            await WaitFor(() => !controller.Busy);
            scene.ClearHover();
            if (hero.GridPosition != home && grid.GetGroundOccupant(home) == null) grid.MoveCreature(hero, home);
            scene.SnapUnitVisual(hero);
        }
    }
}
