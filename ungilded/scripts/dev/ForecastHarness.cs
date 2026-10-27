using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using Ungilded.Combat;
using Ungilded.Knowledge;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Board setup the forecast card spikes share: where the hero stands for each case, the journal
/// reveal and a lent spell.</summary>
internal static class ForecastHarness
{
    /// <summary>Hero next to the rat, the ally on the far side of it so the two flank.</summary>
    public static bool PlaceForStrike(CombatScene scene, ICharacter hero, ICharacter ally, ICharacter rat)
    {
        var grid = scene.Session!.Grid;
        var exec = scene.Session.PlayerActions;
        bool Free(PF2eVec t) => grid.GetTile(t) is { IsBlocked: false } && grid.GetGroundOccupant(t) == null;
        foreach (var side in grid.GetNeighbors(rat.GridPosition))
        {
            var far = rat.GridPosition + (rat.GridPosition - side);
            if (side != hero.GridPosition && !Free(side) || far != ally.GridPosition && !Free(far)) continue;
            grid.MoveCreature(hero, side);
            grid.MoveCreature(ally, far);
            if (!exec.GetStrikeTargets(hero).Contains(rat)) continue;
            scene.SnapUnitVisual(hero);
            scene.SnapUnitVisual(ally);
            return true;
        }
        return false;
    }

    /// <summary>The ally beside the rat and the hero two or three squares off, as the bestiary check stands them.</summary>
    public static bool PlaceForAssault(CombatScene scene, ICharacter hero, ICharacter ally, ICharacter rat, string actionId)
    {
        var grid = scene.Session!.Grid;
        var exec = scene.Session.PlayerActions;
        bool Free(PF2eVec t) => grid.GetTile(t) is { IsBlocked: false } && grid.GetGroundOccupant(t) == null;
        var offsets = new[] { new PF2eVec(2, 0), new PF2eVec(-2, 0), new PF2eVec(0, 2), new PF2eVec(0, -2),
            new PF2eVec(3, 0), new PF2eVec(-3, 0), new PF2eVec(0, 3), new PF2eVec(0, -3) };
        var heroFrom = hero.GridPosition;
        foreach (var offset in offsets)
        {
            var stand = rat.GridPosition + offset;
            if (stand != hero.GridPosition && !Free(stand)) continue;
            grid.MoveCreature(hero, stand);
            if (exec.GetAbilityTargetPreview(hero, actionId, rat.GridPosition) == null) continue;
            scene.SnapUnitVisual(hero);
            scene.SnapUnitVisual(ally);
            return true;
        }
        grid.MoveCreature(hero, heroFrom);
        return false;
    }

    public static void RevealAll(MonsterJournal? journal, ICharacter rat)
    {
        string species = rat.CreatureStats!.CreatureId;
        for (int i = 0; journal != null && i < MonsterJournal.TotalFields && !journal.IsComplete(species); i++)
            journal.Reveal(species, DegreeOfSuccess.CriticalSuccess, rat.Name);
    }

    /// <summary>Lend <paramref name="hero"/> the spell and a sorcerer's slots while <paramref name="aim"/> runs.</summary>
    public static async Task WithLentSpell(PlayerActionExecutor exec, PF2eCharacter hero, SpellCastAction spell, Func<Task> aim)
    {
        bool lentComponent = hero.Spellcasting == null;
        var source = new SpellcastingSource
        {
            SourceName = "Lent", Tradition = SpellcastingTradition.Arcane, CastingType = SpellcastingType.Spontaneous,
            KnowledgeType = SpellKnowledgeType.Repertoire, SpellcastingAbility = AbilityScore.Charisma,
            ProgressionFormula = SpellProgressionFormula.Sorcerer,
        };
        exec.Run(() =>
        {
            if (lentComponent) hero.Spellcasting = new Spellcasting(hero, hero.Stats);
            hero.Spellcasting!.Sources.Add(source);
            hero.Spellcasting.InitializeSlots();
            hero.Spellcasting.Cantrips.Add(spell);
        });
        try { await aim(); }
        finally
        {
            exec.Run(() =>
            {
                hero.Spellcasting!.Cantrips.Remove(spell);
                hero.Spellcasting.Sources.Remove(source);
                hero.Spellcasting.InitializeSlots();
                if (lentComponent) hero.Spellcasting = null!;
            });
        }
    }
}
