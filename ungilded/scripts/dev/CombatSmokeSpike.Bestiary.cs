using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Knowledge;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Bestiary-gated forecast (UNGILDED_SMOKE_BESTIARY): the fight runs with an empty journal, the first hero
/// gains Underhanded Assault and hovers a rat. The Sneak odds, its Perception DC and the Strike's AC read "?"
/// until the journal reveals the rat's AC and Perception; the same hover then shows the numbers.
/// </summary>
public partial class CombatSmokeSpike
{
    private static bool BestiaryRun => OS.GetEnvironment("UNGILDED_SMOKE_BESTIARY").Length > 0;

    private const string UnderhandedAssault = "underhanded-assault";

    /// <summary>The bestiary run starts with a journal that knows nothing.</summary>
    private static void PrepareBestiary(CombatScene scene)
    {
        if (BestiaryRun) scene.Journal = new MonsterJournal();
    }

    private async Task CheckBestiary(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        await WaitFor(() => ReferenceEquals(scene.Controller?.ActingCreature, hero) && scene.Controller?.Busy == false);
        hero.Skills.SetProficiency(Skill.Stealth, ProficiencyLevel.Trained);
        if (SkillActions.ResolveOwnedAction(hero, UnderhandedAssault) == null)
            hero.Features.GrantFeature(RogueFeatCatalog.Create(UnderhandedAssault));

        // The Sneak needs cover or concealment from the rat; standard cover everywhere gives it one.
        var spatial = session.Runtime!.Spatial;
        var cover = spatial.GetTileCover;
        spatial.GetTileCover = (_, _, _) => CoverLevel.Standard;
        try { await CheckBestiaryWithCover(scene, path); }
        finally { spatial.GetTileCover = cover; StealthRules.Reveal(hero); }
    }

    private async Task CheckBestiaryWithCover(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        var exec = session.PlayerActions;
        var grid = session.Grid;
        var journal = scene.Journal!;
        var home = hero.GridPosition;
        // Underhanded Assault needs an ally next to the foe: the other hero stands beside the rat.
        var ally = session.Team1.FirstOrDefault(c => !ReferenceEquals(c, hero) && c.Health?.IsAlive == true);
        Check("a second hero can stand beside a rat", ally != null);
        if (ally == null) return;
        var allyHome = ally.GridPosition;
        ICharacter? rat = null;
        foreach (var candidate in session.Team2.Where(r => r.Health?.IsAlive == true))
        {
            PF2eVec? beside = null;
            foreach (var tile in grid.GetNeighbors(candidate.GridPosition))
                if (grid.GetTile(tile) is { IsBlocked: false } && grid.GetGroundOccupant(tile) == null) { beside = tile; break; }
            if (beside is not { } spot) continue;
            grid.MoveCreature(ally, spot);
            foreach (var offset in new[] { new PF2eVec(2, 0), new PF2eVec(-2, 0), new PF2eVec(0, 2), new PF2eVec(0, -2),
                         new PF2eVec(3, 0), new PF2eVec(-3, 0), new PF2eVec(0, 3), new PF2eVec(0, -3) })
            {
                var stand = candidate.GridPosition + offset;
                if (grid.GetTile(stand) is not { IsBlocked: false } || grid.GetGroundOccupant(stand) != null) continue;
                grid.MoveCreature(hero, stand);
                if (exec.GetAbilityTargetPreview(hero, UnderhandedAssault, candidate.GridPosition) != null) { rat = candidate; break; }
                grid.MoveCreature(hero, home);
            }
            if (rat != null) break;
            grid.MoveCreature(ally, allyHome);
        }
        Check("the hero can stand where Underhanded Assault reaches a rat", rat != null);
        if (rat == null) return;
        scene.SnapUnitVisual(hero);
        scene.SnapUnitVisual(ally);
        string species = rat.CreatureStats!.CreatureId;
        Check("the journal lists the rat with nothing revealed", journal.IsEncountered(species) && journal.KnownCount(species) == 0);

        try
        {
            var masked = await AimAndHover(scene, UnderhandedAssault, rat);
            GD.Print($"[CombatSmoke] bestiary masked: {ForecastProbe.Describe(masked)}");
            var maskedSneak = ForecastProbe.Roll(masked, "Sneak");
            var maskedStrike = masked?.Deciding;
            Check($"an unknown rat masks the Sneak odds, its Perception DC and the AC ({ForecastProbe.Describe(masked)})",
                maskedSneak != null && maskedSneak.Chance == null && maskedSneak.DefenceText.EndsWith($"Perc {BestiaryGate.Hidden}")
                && maskedStrike != null && maskedStrike.Chance == null && maskedStrike.DefenceText == $"vs AC {BestiaryGate.Hidden}");
            if (path.Length > 0 && masked != null) await SaveForecast(WithSuffix(path, "_masked"), "masked Underhanded Assault");
            scene.Controller!.Cancel();
            scene.ClearHover();

            journal.Reveal(species, DegreeOfSuccess.CriticalSuccess, rat.Name,
                new[] { CreatureKnowledgeField.AC, CreatureKnowledgeField.Perception });
            var shown = await AimAndHover(scene, UnderhandedAssault, rat);
            GD.Print($"[CombatSmoke] bestiary known: {ForecastProbe.Describe(shown)}");
            var sneak = ForecastProbe.Roll(shown, "Sneak");
            Check($"a known AC and Perception show the Sneak odds, its DC and the hit odds ({ForecastProbe.Describe(shown)})",
                sneak?.Chance != null && !sneak.DefenceText.Contains(BestiaryGate.Hidden)
                && shown?.Deciding is { Chance: not null } strike && !strike.DefenceText.Contains(BestiaryGate.Hidden));
            if (path.Length > 0 && shown != null) await SaveForecast(WithSuffix(path, "_known"), "known Underhanded Assault");
        }
        finally
        {
            scene.Controller!.Cancel();
            await WaitFor(() => !scene.Controller.Busy);
            scene.ClearHover();
            if (hero.GridPosition != home && grid.GetGroundOccupant(home) == null) grid.MoveCreature(hero, home);
            if (ally.GridPosition != allyHome && grid.GetGroundOccupant(allyHome) == null) grid.MoveCreature(ally, allyHome);
            scene.SnapUnitVisual(hero);
            scene.SnapUnitVisual(ally);
        }
    }

    private static string WithSuffix(string path, string suffix)
        => path.GetBaseDir().PathJoin(path.GetFile().GetBaseName() + suffix + ".png");
}
