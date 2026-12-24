using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.Zones;
using PF2e.Utilities;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// UNGILDED_SMOKE_GREASE: the hero aims Grease (area form) from the command flow, picking three squares from the
/// nearest rat's square and hovering a fourth, and the run saves combat_smoke_grease_aim.png. It cancels, makes a
/// Grease zone on four contiguous squares there, checks that the zone mesh draws them, saves combat_smoke_grease.png,
/// then dismisses the zone.
/// </summary>
public partial class CombatSmokeSpike
{
    private async Task CaptureGrease(CombatScene scene, string path)
    {
        var session = scene.Session!;
        var hero = session.CurrentActor!;
        var bridge = session.SpellZones;
        Check("the zone bridge is attached", bridge != null);
        if (bridge == null) return;

        var preparation = SpellCatalog.Create("grease");
        int areaIndex = preparation.Spell.CostVariants.FindIndex(v => v.Label == "Area");
        var rat = NearestRat(session, hero);
        var squares = await AimGrease(scene, hero, areaIndex, rat, path.GetBaseDir().PathJoin("combat_smoke_grease_aim.png"));

        var spell = preparation.CreateExecution(preparation.Spell.CostVariants[areaIndex]);
        var ctx = new SpellContext
        {
            Caster = hero, SourceAction = spell, Spell = spell.Spell, CastLevel = 1, ActiveVariant = spell.ActiveVariant,
            Targets = new List<ICharacter>(),
            AreaResult = new AreaTargetResult { Origin = squares[0], AffectedTiles = squares, AreaType = AreaType.Squares },
        };
        var definition = spell.Spell.TargetComponents.OfType<SpellZoneComponent>().Single().DefinitionFor(ctx);
        SpellZone? zone;
        using (session.Runtime!.Enter()) zone = bridge.Registry.CreateFromCast(ctx, definition);
        Check("Grease makes a zone on the 4 chosen squares", zone != null && zone.Tiles.Count == 4 && squares.All(zone.Contains));

        await WaitSeconds(SettleSeconds);
        var mesh = scene.GetNode<SpellZoneMesh3D>("%SpellZones");
        Check($"the zone mesh draws the Grease squares ({mesh.TileCount})", mesh.TileCount == 4);
        Check("the Grease capture saved", SaveViewportCapture(path, ShotSize) == Error.Ok);
        if (zone != null)
        {
            using var entered = session.Runtime.Enter();
            bridge.Registry.Dismiss(zone);
        }
        await WaitSeconds(SettleSeconds);
    }

    /// <summary>Pick Grease's area form, click three squares grown from the rat's square, hover the fourth, capture,
    /// click it, check the pick is full, then cancel. Returns the four squares.</summary>
    private async Task<List<PF2eVec>> AimGrease(CombatScene scene, ICharacter hero, int areaIndex, ICharacter rat, string shot)
    {
        var controller = scene.Controller!;
        // The harness heroes do not know Grease and it is not a preset spell, so the aim lends it through the
        // cantrip list, and lends a spellcasting component to a hero that has none.
        var lent = SpellCatalog.Create("grease");
        var character = (PF2eCharacter)hero;
        bool lentComponent = character.Spellcasting == null;
        if (lentComponent) character.Spellcasting = new PF2e.CharacterComponents.Spellcasting();
        character.Spellcasting!.Cantrips.Add(lent);
        try { return await AimLentGrease(scene, controller, hero, areaIndex, rat, shot); }
        finally
        {
            character.Spellcasting.Cantrips.Remove(lent);
            if (lentComponent) character.Spellcasting = null!;
        }
    }

    private async Task<List<PF2eVec>> AimLentGrease(CombatScene scene, PlayerTurnController controller, ICharacter hero,
        int areaIndex, ICharacter rat, string shot)
    {
        var plan = scene.Session!.PlayerActions.GetSpellTargets(hero, "grease", areaIndex);
        Check("Grease aims at contiguous squares", plan.Kind == TargetingKind.SquaresAim && plan.SquareCount == 4);
        List<PF2eVec> squares;
        using (scene.Session.Runtime!.Enter())
        {
            var seed = plan.Tiles.Contains(rat.GridPosition) ? rat.GridPosition
                : plan.Tiles.OrderBy(t => AreaCalculator.GetPF2eDistance(t, rat.GridPosition)).First();
            squares = ContiguousSquares.Grow(seed, 4, plan.Tiles.Contains,
                set => -set.Sum(t => AreaCalculator.GetPF2eDistance(t, rat.GridPosition)));
        }

        controller.BeginSpell("grease", areaIndex);
        Check("the controller picks squares", controller.Mode == PlayerTurnMode.SelectingAreaSquares);
        foreach (var square in squares.Take(3)) controller.TileClicked(square);
        controller.TileHovered(squares[3]);
        await WaitSeconds(SettleSeconds);
        Check("the Grease aim capture saved", SaveViewportCapture(shot, ShotSize) == Error.Ok);
        controller.TileClicked(squares[3]);
        Check("4 squares are chosen", controller.ChosenSquares.Count == 4);
        controller.TileClicked(squares[3]);
        Check("the last square leaves", controller.ChosenSquares.Count == 3);
        controller.TileClicked(squares[3]);
        Check("a square leaves and joins again", controller.ChosenSquares.Count == 4);
        controller.Cancel();
        Check("cancel clears the pick", controller.ChosenSquares.Count == 0 && controller.Mode == PlayerTurnMode.Idle);
        await WaitSeconds(SettleSeconds);
        return squares;
    }

    /// <summary>The rat closest to the hero, so the zone sits in the opening camera frame.</summary>
    private static ICharacter NearestRat(CombatSession session, ICharacter hero)
    {
        using var entered = session.Runtime!.Enter();
        return session.Team2.OrderBy(r => AreaCalculator.GetPF2eDistance(hero.GridPosition, r.GridPosition)).First();
    }
}
