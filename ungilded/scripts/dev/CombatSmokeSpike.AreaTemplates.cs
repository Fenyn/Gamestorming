using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Utilities;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// UNGILDED_SMOKE_AREA_TEMPLATES=1 (rendered only): the second foe is the Large Sewer Tyrant. At the first hero turn the
/// hero aims a 5-foot and a 10-foot burst at a corner, a 15-foot cone straight and diagonally, a 30-foot line and a
/// 60-foot line at a shallow free angle, and the board shows a 10-foot emanation from the Tyrant's 2x2 space. Each
/// preview must equal Core's squares; the run saves area_burst_5ft.png, area_burst_10ft.png,
/// area_cone_15ft_straight.png, area_cone_15ft_diagonal.png, area_line_30ft.png, area_line_60ft_shallow.png and
/// area_emanation_large.png beside the board capture.
/// </summary>
public partial class CombatSmokeSpike
{
    private static bool AreaTemplatesRun => OS.GetEnvironment("UNGILDED_SMOKE_AREA_TEMPLATES").Length > 0;

    internal static SpellCastAction TemplateSpell(string id, AreaType type, int feet, int rangeFeet) => new()
    {
        SpellId = id, ActionName = id, ActionCostCount = 2, RequiresAreaTarget = true, TargetMode = TargetMode.Enemies,
        Area = new AreaDefinition { Type = type, SizeInFeet = feet, RangeInFeet = rangeFeet },
        Spell = new SpellDefinition
        {
            SpellLevel = 0, Traditions = new List<SpellcastingTradition> { SpellcastingTradition.Arcane },
            DefenseType = SpellDefenseType.BasicSave, SaveType = SavingThrow.Reflex,
            DamageFormula = new DiceFormula(1, 4, 0), DamageType = DamageType.Fire,
        },
    };

    private async Task CaptureAreaTemplates(CombatScene scene, string directory)
    {
        var session = scene.Session!;
        var hero = (PF2eCharacter)session.CurrentActor!;
        var controller = scene.Controller!;

        foreach (var (feet, squares) in new[] { (5, 4), (10, 12) })
        {
            var spell = TemplateSpell($"template-burst-{feet}", AreaType.Burst, feet, 60);
            await WithLentSpell(hero, spell, async () =>
            {
                var plan = session.PlayerActions.GetSpellTargets(hero, spell.SpellId, -1);
                // A corner about 3 squares out whose whole burst is open ground.
                var corner = plan.Tiles
                    .Where(c => session.PlayerActions.GetAreaTemplateTiles(hero, spell.SpellId, c) is var t
                        && t.Count == squares && t.All(s => session.Grid.GetTile(s) != null))
                    .OrderBy(c => System.Math.Abs(session.Query(() => AreaTemplates.DistanceToCorner(hero.GridPosition, hero.TileWidth, 0, c)) - 3))
                    .ThenBy(c => c.x).ThenBy(c => c.y).Cast<PF2eVec?>().FirstOrDefault();
                Check($"a {feet}-foot burst corner with open ground exists", corner.HasValue);
                if (corner is not { } at) return;
                controller.BeginSpell(spell.SpellId, -1);
                scene.HoverCorner(at);
                var core = session.Query(() => AreaCalculator.GetBurstTiles(at, feet / 5));
                Check($"the {feet}-foot burst from corner ({at.x},{at.y}) covers {squares} squares, {2 * feet / 5} across",
                    core.Count == squares && core.Max(t => t.x) - core.Min(t => t.x) + 1 == 2 * feet / 5);
                await SaveTemplateShot(scene, hero, at, directory.PathJoin($"area_burst_{feet}ft.png"));
                controller.Cancel();
            });
        }

        var cone = TemplateSpell("template-cone-15", AreaType.Cone, 15, 0);
        await WithLentSpell(hero, cone, async () =>
        {
            foreach (bool diagonal in new[] { false, true })
            {
                int squares = diagonal ? 6 : 7;
                var first = AreaTemplates.FirstSquares(hero.GridPosition, hero.TileWidth)
                    .Where(f => AreaTemplates.DirectionOfFirstSquare(hero.GridPosition, hero.TileWidth, f) is var d && (d.x != 0 && d.y != 0) == diagonal)
                    .Where(f => session.PlayerActions.GetAreaTemplateTiles(hero, cone.SpellId, f).Count == squares)
                    .Cast<PF2eVec?>().FirstOrDefault();
                string kind = diagonal ? "diagonal" : "straight";
                Check($"a {kind} 15-foot cone with open ground exists", first.HasValue);
                if (first is not { } at) continue;
                controller.BeginSpell(cone.SpellId, -1);
                controller.TileHovered(at);
                var core = AreaCalculator.GetConeTiles(hero.GridPosition, hero.TileWidth, at, 3);
                Check($"the {kind} 15-foot cone covers {squares} squares ({core.Count})", core.Count == squares);
                await SaveTemplateShot(scene, hero, at, directory.PathJoin($"area_cone_15ft_{kind}.png"));
                controller.Cancel();
            }
        });

        var line = TemplateSpell("template-line-30", AreaType.Line, 30, 0);
        await WithLentSpell(hero, line, async () =>
        {
            var first = AreaTemplates.FirstSquares(hero.GridPosition, hero.TileWidth)
                .Where(f => AreaTemplates.DirectionOfFirstSquare(hero.GridPosition, hero.TileWidth, f) is var d && (d.x == 0 || d.y == 0))
                .OrderByDescending(f => session.PlayerActions.GetAreaTemplateTiles(hero, line.SpellId, f).Count)
                .Cast<PF2eVec?>().FirstOrDefault();
            Check("a 30-foot line has a first square", first.HasValue);
            if (first is not { } at) return;
            controller.BeginSpell(line.SpellId, -1);
            controller.TileHovered(at);
            var core = AreaCalculator.GetLineTiles(hero.GridPosition, hero.TileWidth, at, 6, 1);
            Check($"the 30-foot line is 6 squares in one column or row ({core.Count})",
                core.Count == 6 && (core.Select(t => t.x).Distinct().Count() == 1 || core.Select(t => t.y).Distinct().Count() == 1));
            await SaveTemplateShot(scene, hero, at, directory.PathJoin("area_line_30ft.png"));
            controller.Cancel();
        });

        var longLine = TemplateSpell("template-line-60", AreaType.Line, 60, 0);
        await WithLentSpell(hero, longLine, async () =>
        {
            // A free aim at a shallow angle (one square across for every three along), toward the most open side.
            var centre = new PF2e.Vector2(hero.GridPosition.x + hero.TileWidth / 2f, hero.GridPosition.y + hero.TileWidth / 2f);
            var offsets = new[] { (9f, 3f), (9f, -3f), (-9f, 3f), (-9f, -3f), (3f, 9f), (-3f, 9f), (3f, -9f), (-3f, -9f) };
            List<PF2eVec> Template(PF2e.Vector2 p) => session.PlayerActions.GetAreaTemplateTiles(hero, longLine.SpellId,
                AreaTemplates.SquareOf(p), -1, p);
            // An uncut 60-foot line at this angle is 11 squares (rows of 3, 3, 3, 2 on the area sheet); prefer one on
            // level open floor.
            bool Open(PF2eVec t) => session.Grid.GetTile(t) is { IsBlocked: false } tile && !tile.Inaccessible;
            var point = offsets.Select(o => new PF2e.Vector2(centre.x + o.Item1 + 0.13f, centre.y + o.Item2 + 0.07f))
                .Where(p => session.Grid.GetTile(AreaTemplates.SquareOf(p)) != null)
                .OrderByDescending(p => Template(p) is var t ? (t.Count == 11 ? 100 : 0) + t.Count(Open) : 0)
                .Cast<PF2e.Vector2?>().FirstOrDefault();
            Check("a shallow 60-foot line aim point is on the board", point.HasValue);
            if (point is not { } at) return;
            controller.BeginSpell(longLine.SpellId, -1);
            Check("the line aims at the pointer's point", controller.Mode == PlayerTurnMode.SelectingAreaOrigin);
            scene.HoverPoint(at);
            var preview = Template(at);
            var core = session.Query(() => AreaCalculator.GetAreaTiles(hero.GridPosition, at,
                new AreaDefinition { Type = AreaType.Line, SizeInFeet = 60 }, hero.TileWidth));
            bool stepped = preview.Select(t => t.x).Distinct().Count() > 1 && preview.Select(t => t.y).Distinct().Count() > 1;
            Check($"the shallow line preview is Core's line ({preview.Count} squares) and steps sideways", preview.ToHashSet().SetEquals(core) && stepped);
            await SaveTemplateShot(scene, hero, AreaTemplates.SquareOf(at), directory.PathJoin("area_line_60ft_shallow.png"));
            controller.Cancel();
        });

        var tyrant = session.Team2.FirstOrDefault(c => c.TileWidth >= 2);
        Check("a Large foe stands on the board", tyrant != null);
        if (tyrant == null) return;
        var emanation = session.Query(() => AreaCalculator.GetAreaTiles(tyrant.GridPosition, tyrant.GridPosition,
            new AreaDefinition { Type = AreaType.Emanation, SizeInFeet = 10, ExcludeCaster = true }, tyrant.TileWidth));
        var space = PF2e.Utilities.CreatureSizeHelper.GetOccupiedTiles(tyrant.GridPosition, tyrant.TileWidth);
        Check($"the Large emanation leaves out the 2x2 space and holds at most 28 squares ({emanation.Count})",
            emanation.Count <= 28 && !emanation.Any(space.Contains));
        scene.ShowAreaPreview(emanation);
        var far = new PF2eVec(tyrant.GridPosition.x + tyrant.TileWidth, tyrant.GridPosition.y + tyrant.TileWidth);
        scene.FrameTiles(tyrant.GridPosition, far);
        await WaitSeconds(SettleSeconds * 2);
        Check("the Large emanation capture saved", SaveViewportCapture(directory.PathJoin("area_emanation_large.png"), ShotSize) == Error.Ok);
        scene.ShowAreaPreview(System.Array.Empty<PF2eVec>());
        scene.RestoreCamera();
        await WaitSeconds(SettleSeconds);
    }

    private async Task SaveTemplateShot(CombatScene scene, ICharacter hero, PF2eVec aim, string path)
    {
        scene.FrameTiles(hero.GridPosition, aim);
        await WaitSeconds(SettleSeconds * 2);
        Check($"{path.GetFile()} saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
        scene.RestoreCamera();
        await WaitSeconds(SettleSeconds);
    }
}
