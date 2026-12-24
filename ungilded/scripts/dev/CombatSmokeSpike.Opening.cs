using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Dev;

/// <summary>
/// Opening-Strike forecast check (torch run): the acting hero picks a Strike-making action from the menu
/// (Sudden Charge, Vicious Swing, Double Slice...) and hovers a rat. The forecast must be Core's preview of
/// that action's own first Strike, with the action's weapon, MAP, penalties and extra dice.
/// </summary>
public partial class CombatSmokeSpike
{
    private async Task CaptureOpeningStrike(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        var exec = session.PlayerActions;
        foreach (var entry in exec.GetSkillEntries(hero).Where(e => e.Castable))
        {
            if (SkillActions.ResolveOwnedAction(hero, entry.ActionId) is not IOpeningStrike action) continue;
            var rat = session.Team2.FirstOrDefault(r => r.Health?.IsAlive == true
                && CreatureTargetTiles.For(r).Any(tile => exec.GetAbilityTargetPreview(hero, entry.ActionId, tile) != null));
            if (rat == null) continue;

            var shown = await AimAndHover(scene, entry.ActionId, rat);
            var core = session.Query(() => CombatPreviewCalculator.CalculateOpeningStrikePreview(hero, rat, (BaseAction)action));
            var strikeMods = ForecastProbe.Mods(shown?.Deciding);
            string chips = string.Join(", ", ForecastProbe.ModTexts(strikeMods));
            var parts = ForecastProbe.PartTexts(shown);
            GD.Print($"[CombatSmoke] {entry.Name} on {rat.Name}: {ForecastProbe.Describe(shown)} | {chips} | {string.Join(", ", parts)}");
            Check($"{entry.Name} shows its own opening-Strike forecast ({ForecastProbe.Describe(shown)})",
                shown != null && core != null && shown.Action == entry.Name && shown.Deciding?.Ledger.Side == RollSide.Attack
                && shown.Result?.Parts.FirstOrDefault()?.Label == core.WeaponName);
            Check($"{entry.Name}'s Strike ledger lists every modifier Core applies ({chips})",
                shown != null && core != null && strikeMods.Count == core.AttackModifiers.Count + core.DefenseModifiers.Count);
            if (path.Length > 0 && shown != null) await SaveForecast(path, entry.Name);
            scene.Controller!.Cancel();
            scene.ClearHover();
            return;
        }
        GD.Print($"[CombatSmoke] {hero.Name} has no opening-Strike action with a rat in range; capture skipped");
    }

    /// <summary>
    /// Sudden Charge previews from the square the charge ends on. The ally stands across the rat from that
    /// square, so the forecast shows the flank the hero does not have where it stands, and the hero stays put.
    /// The ally goes back afterwards.
    /// </summary>
    private async Task CaptureChargeFlank(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        var exec = session.PlayerActions;
        if (SkillActions.ResolveOwnedAction(hero, "sudden-charge") is not SuddenChargeAction charge
            || !exec.GetSkillEntries(hero).Any(e => e.ActionId == "sudden-charge" && e.Castable))
        {
            GD.Print($"[CombatSmoke] {hero.Name} cannot Sudden Charge; flank capture skipped");
            return;
        }
        var ally = session.Team1.FirstOrDefault(c => !ReferenceEquals(c, hero) && c.Health?.IsAlive == true);
        var grid = session.Grid;
        foreach (var rat in session.Team2.Where(r => r.Health?.IsAlive == true))
        {
            if (ally == null || exec.Skills.StrikeOrigin(hero, charge, rat) is not { } square || square == hero.GridPosition) continue;
            var across = rat.GridPosition + (rat.GridPosition - square);
            if (grid.GetTile(across) is not { IsBlocked: false } || grid.GetGroundOccupant(across) != null) continue;
            var home = ally.GridPosition;
            grid.MoveCreature(ally, across);
            scene.SnapUnitVisual(ally);
            try
            {
                if (exec.Skills.StrikeOrigin(hero, charge, rat) != square) continue;
                var start = hero.GridPosition;
                var here = session.Query(() => CombatPreviewCalculator.CalculateOpeningStrikePreview(hero, rat, charge));
                var shown = await AimAndHover(scene, "sudden-charge", rat);
                var mods = ForecastProbe.Mods(shown);
                string chips = string.Join(", ", ForecastProbe.ModTexts(mods));
                GD.Print($"[CombatSmoke] Sudden Charge on {rat.Name} from ({square.x},{square.y}), ally at ({across.x},{across.y}): {chips}");
                Check($"Sudden Charge previews the flank of its charge square ({chips})",
                    shown != null && mods.Any(m => m.Label.StartsWith("Off-guard (Flanking")));
                Check("the hero has no flank where it stands, so the flank comes from the charge square",
                    here != null && !here.DefenseModifiers.Any(m => m.Source?.Contains("Flanking") == true));
                Check($"the forecast does not move the hero ({hero.GridPosition.x},{hero.GridPosition.y})",
                    hero.GridPosition == start && ReferenceEquals(grid.GetGroundOccupant(start), hero));
                if (path.Length > 0 && shown != null) await SaveForecast(path, "Sudden Charge flank");
                scene.Controller!.Cancel();
                scene.ClearHover();
                return;
            }
            finally
            {
                grid.MoveCreature(ally, home);
                scene.SnapUnitVisual(ally);
            }
        }
        Check("a rat has an open square across from the Sudden Charge square for the ally", false);
    }
}
