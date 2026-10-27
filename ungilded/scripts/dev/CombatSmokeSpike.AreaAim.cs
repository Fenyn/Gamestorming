using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.StrikeMods;
using PF2e.Utilities;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// UNGILDED_SMOKE_GREASE_OBJECT: the hero aims Grease's object form, hovers the other hero, who holds a weapon, and the
/// run saves combat_smoke_grease_object.png. UNGILDED_SMOKE_AREA_WALL: the hero aims Mud Pit (a 15-foot burst) next to
/// a wall, and the run saves combat_smoke_area_wall.png with the template cut off behind the wall. Both lend the hero
/// the spell and a sorcerer's slots for the aim and take them back after.
/// </summary>
public partial class CombatSmokeSpike
{
    private async Task CaptureGreaseObject(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = (PF2eCharacter)session.CurrentActor!;
        var holder = session.Team1.FirstOrDefault(c => !ReferenceEquals(c, hero) && c.Equipment?.MainHandWeapon != null);
        Check("another hero holds a weapon", holder != null);
        if (holder == null) return;

        var spell = SpellCatalog.Create("grease");
        await WithLentSpell(hero, spell, async () =>
        {
            int objectIndex = spell.Spell.CostVariants.FindIndex(v => v.Label == "Object");
            var plan = session.PlayerActions.GetSpellTargets(hero, "grease", objectIndex);
            Check("Grease's object form aims at one creature", plan.Kind == TargetingKind.SingleAny);
            Check($"{holder.Name} holds a greasable item", plan.Tiles.Contains(holder.GridPosition));
            Check("a rat with no item is no Grease target", session.Team2.All(r => !plan.Tiles.Contains(r.GridPosition)));
            var choices = ((IItemTargetSpell)spell).ItemChoices(hero, holder);
            Check($"the item choice lists the held weapon first ({string.Join(", ", choices.Select(i => i.ItemName))})",
                choices.Count > 0 && ReferenceEquals(choices[0], holder.Equipment.MainHandWeapon));

            var controller = scene.Controller!;
            controller.BeginSpell("grease", objectIndex);
            Check("the controller picks a Grease target", controller.Mode == PlayerTurnMode.SelectingSpellTarget);
            controller.TileHovered(holder.GridPosition);
            await WaitSeconds(SettleSeconds);
            Check("the Grease object capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
            controller.Cancel();
            await WaitSeconds(SettleSeconds);
        });
    }

    private async Task CaptureAreaWall(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = (PF2eCharacter)session.CurrentActor!;
        var grid = session.Grid;
        var sight = new GridSpatialRules(grid);
        var spell = SpellCatalog.Create("mud-pit");
        await WithLentSpell(hero, spell, async () =>
        {
            var plan = session.PlayerActions.GetSpellTargets(hero, "mud-pit", -1);
            Check("Mud Pit aims at a burst origin", plan.Kind == TargetingKind.AreaAim && plan.Tiles.Count > 0);
            int range = spell.Area.RangeInTiles;
            var hidden = grid.AllTiles.Where(t => !t.IsBlocked
                    && AreaCalculator.GetPF2eDistance(hero.GridPosition, t.GridPosition) <= range
                    && !sight.HasLineOfEffect(hero.GridPosition, t.GridPosition))
                .Select(t => t.GridPosition).ToList();
            Check($"no origin is lit behind a wall ({hidden.Count} squares in range have no line of effect)",
                hidden.All(t => !plan.Tiles.Contains(t)));
            Check("no origin is lit on a wall", plan.Tiles.All(t => grid.GetTile(t)?.Inaccessible != true || grid.GetTile(t)?.ProvidesCover != true));

            int size = spell.Area.SizeInTiles;
            int Cut(PF2eVec origin) => AreaCalculator.GetBurstTiles(origin, size)
                .Count(t => grid.GetTile(t) is { IsBlocked: false } && !sight.HasLineOfEffect(origin, t));
            // The origin in the opening camera frame (6 squares from the hero) whose burst the walls cut most.
            var origin = plan.Tiles.Where(t => Cut(t) > 0 && AreaCalculator.GetPF2eDistance(hero.GridPosition, t) <= 6)
                .OrderByDescending(Cut).ThenBy(t => AreaCalculator.GetPF2eDistance(hero.GridPosition, t)).FirstOrDefault();
            Check("an origin near a wall exists", Cut(origin) > 0);
            if (Cut(origin) == 0) return;

            var template = session.PlayerActions.GetAreaTemplateTiles(hero, "mud-pit", origin);
            var full = AreaCalculator.GetBurstTiles(origin, size);
            Check($"the template leaves out the {full.Count - template.Count} squares the wall hides from ({origin.x},{origin.y})",
                template.Count < full.Count && template.All(t => t == origin || sight.HasLineOfEffect(origin, t)));

            var controller = scene.Controller!;
            controller.BeginSpell("mud-pit", -1);
            Check("the controller picks a burst origin", controller.Mode == PlayerTurnMode.SelectingAreaOrigin);
            controller.TileHovered(origin);
            await WaitSeconds(SettleSeconds);
            Check("the area-wall capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
            controller.Cancel();
            await WaitSeconds(SettleSeconds);
        });
    }

    private const string TargetWallSpell = "frostbite";

    /// <summary>
    /// UNGILDED_SMOKE_TARGET_WALL: one rat stands behind a wall in Frostbite's range and one in the open; the hero
    /// aims Frostbite, the open rat is lit and the walled one is not, and the run saves combat_smoke_target_wall.png.
    /// The rats go back to their squares after.
    /// </summary>
    private async Task CaptureTargetWall(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = (PF2eCharacter)session.CurrentActor!;
        var grid = session.Grid;
        var sight = new GridSpatialRules(grid);
        var rats = session.Team2.Where(r => r.Health?.IsDead != true).Take(2).ToList();
        Check("two rats stand for the line-of-effect capture", rats.Count == 2);
        if (rats.Count < 2) return;
        var spell = SpellCatalog.Create(TargetWallSpell);
        int range = spell.Area.RangeInTiles;
        bool Free(PF2e.Grid.TileData t) => !t.IsBlocked && grid.GetGroundOccupant(t.GridPosition) == null;
        int From(PF2eVec t) => AreaCalculator.GetPF2eDistance(hero.GridPosition, t);
        var behind = grid.AllTiles.Where(t => Free(t) && From(t.GridPosition) <= range
                && !sight.HasLineOfEffect(hero.GridPosition, t.GridPosition))
            .Select(t => t.GridPosition).OrderBy(From).FirstOrDefault(new PF2eVec(-1, -1));
        Check($"a free square within {range} squares sits behind a wall", behind.x >= 0);
        if (behind.x < 0) return;
        var open = grid.AllTiles.Where(t => Free(t) && From(t.GridPosition) is >= 2 and <= 4 && sight.HasLineOfEffect(hero.GridPosition, t.GridPosition))
            .Select(t => t.GridPosition).OrderBy(t => AreaCalculator.GetPF2eDistance(t, behind)).First();

        foreach (var rat in rats)
            GD.Print($"[CombatSmoke] {rat.Name} at ({rat.GridPosition.x},{rat.GridPosition.y}): light {session.LightAt(rat.GridPosition)}, "
                + $"seen by {hero.Name} as {PF2e.Utilities.RevealingStabRules.GetDetectionState(hero, rat)}");
        var homes = rats.Select(r => r.GridPosition).ToList();
        grid.MoveCreature(rats[0], behind);
        grid.MoveCreature(rats[1], open);
        foreach (var rat in rats) scene.SnapUnitVisual(rat);
        try
        {
            await WithLentSpell(hero, spell, async () =>
            {
                var plan = session.PlayerActions.GetSpellTargets(hero, TargetWallSpell, -1);
                Check($"the rat in the open at ({open.x},{open.y}) is lit", plan.Tiles.Contains(open));
                Check($"the rat behind the wall at ({behind.x},{behind.y}) is not lit", !plan.Tiles.Contains(behind));

                var controller = scene.Controller!;
                controller.BeginSpell(TargetWallSpell, -1);
                Check($"the controller picks {spell.ActionName} targets",
                    controller.Mode is PlayerTurnMode.SelectingSpellTarget or PlayerTurnMode.SelectingSpellTargets);
                controller.TileHovered(open);
                scene.FrameTiles(hero.GridPosition, behind);
                await WaitSeconds(SettleSeconds * 2);
                Check("the target-wall capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
                controller.Cancel();
                scene.RestoreCamera();
                await WaitSeconds(SettleSeconds);
            });
        }
        finally
        {
            for (int i = 0; i < rats.Count; i++) grid.MoveCreature(rats[i], homes[i]);
            foreach (var rat in rats) scene.SnapUnitVisual(rat);
        }
    }

    /// <summary>Lend <paramref name="hero"/> the spell and a sorcerer's slots while <paramref name="aim"/> runs.
    /// The harness heroes cast no spells.</summary>
    private static async Task WithLentSpell(PF2eCharacter hero, SpellCastAction spell, Func<Task> aim)
    {
        bool lentComponent = hero.Spellcasting == null;
        if (lentComponent) hero.Spellcasting = new PF2e.CharacterComponents.Spellcasting(hero, hero.Stats);
        var source = new SpellcastingSource
        {
            SourceName = "Lent", Tradition = SpellcastingTradition.Arcane, CastingType = SpellcastingType.Spontaneous,
            KnowledgeType = SpellKnowledgeType.Repertoire, SpellcastingAbility = AbilityScore.Charisma,
            ProgressionFormula = SpellProgressionFormula.Sorcerer,
        };
        hero.Spellcasting!.Sources.Add(source);
        hero.Spellcasting.InitializeSlots();
        hero.Spellcasting.Cantrips.Add(spell);
        try { await aim(); }
        finally
        {
            hero.Spellcasting.Cantrips.Remove(spell);
            hero.Spellcasting.Sources.Remove(source);
            hero.Spellcasting.InitializeSlots();
            if (lentComponent) hero.Spellcasting = null!;
        }
    }
}
