using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Events;
using PF2e.Grid;
using PF2e.Spellcasting.Compulsion;
using PF2e.Spellcasting.StrikeMods;
using PF2e.Spellcasting.Summoning;
using PF2e.Spellcasting.Sustain;
using PF2e.Spellcasting.Walls;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>Picks a square for the actor. Null when the player backs out.</summary>
internal delegate Task<PF2eVec?> TileChooser(ICharacter actor, ICharacter? target, IReadOnlyList<PF2eVec> tiles);

/// <summary>
/// The choices a player caster makes before a cast resolves: the item an item-target spell aims at, Command's order, where Phantasmal
/// Treasure appears, the creature and square of a summon, and a wall's placement. Options go
/// through the caster's runtime <see cref="EncounterChoices.RequestOption"/> (the session's prompt), squares through
/// the <see cref="TileChooser"/> (the board's tile pick).
/// </summary>
internal static class SpellCastChoices
{
    internal const string CommandSpellId = "command";
    internal const string TreasureSpellId = "phantasmal-treasure";

    /// <summary>The most creatures a summon offers, highest level first.</summary>
    private const int MaxSummonOptions = 12;

    private static readonly (string Label, CommandOrder Order)[] Orders =
    {
        ("Approach", CommandOrder.Approach), ("Run away", CommandOrder.RunAway), ("Release", CommandOrder.Release),
        ("Drop prone", CommandOrder.DropProne), ("Stand in place", CommandOrder.StandInPlace),
    };

    private static readonly (string Label, PF2eVec Side)[] Sides =
    {
        ("North", new PF2eVec(0, -1)), ("East", new PF2eVec(1, 0)), ("South", new PF2eVec(0, 1)), ("West", new PF2eVec(-1, 0)),
    };

    /// <summary>A cast the host places itself before it resolves, so it takes no aim from the board.</summary>
    internal static bool IsStaged(SpellCastAction spell)
        => spell is SpellWallCastAction { ShapeRules: not null } || spell is LastingSpellCastAction { Behavior: SummonSpellBehavior };

    /// <summary>Ask the caster's choices for <paramref name="execution"/>. False when the player backed
    /// out; the cast then spends nothing.</summary>
    internal static async Task<bool> PrepareAsync(SpellCastAction execution, ICharacter caster, ICharacter? primary,
        BattleGrid grid, TileChooser? chooseTile)
    {
        if (!await ChooseItem(execution, caster, primary)) return false;
        if (execution.SpellId == CommandSpellId && !await ChooseOrder(execution, caster)) return false;
        if (execution.SpellId == TreasureSpellId && !await ChooseTreasure(execution, caster, primary, grid, chooseTile)) return false;
        if (execution is LastingSpellCastAction { Behavior: SummonSpellBehavior summon }
            && !await ChooseSummon(summon, execution, caster, grid, chooseTile)) return false;
        if (execution is SpellWallCastAction { ShapeRules: not null } wall && !await StageWall(wall, caster, grid, chooseTile))
            return false;
        return true;
    }

    /// <summary>Stage the item an item-target cast (Grease's object form, a Strike-1 weapon spell) aims at, before the
    /// cast shows. Skip cancels the cast.</summary>
    private static async Task<bool> ChooseItem(SpellCastAction execution, ICharacter caster, ICharacter? primary)
    {
        if (execution is not IItemTargetSpell { TargetItem: null, ChoosesItemBeforeCast: true } spell || primary == null) return true;
        var choices = spell.ItemChoices(caster, primary);
        if (choices.Count == 0) return true;
        // With no prompt the first item is taken; a prompt answered with Skip cancels the cast.
        var prompts = execution.RequireRuntime(caster).Choices;
        var item = choices.Count == 1 || !prompts.HasItemHandler ? choices[0]
            : await prompts.RequestItem(caster, primary, execution.ActionName, choices);
        if (item == null) return false;
        spell.TargetItem = item;
        return true;
    }

    private static async Task<bool> ChooseOrder(SpellCastAction execution, ICharacter caster)
    {
        var picked = await execution.RequireRuntime(caster).Choices.RequestOption(caster, "Command", Orders.Select(o => o.Label).ToArray());
        int index = Array.FindIndex(Orders, o => o.Label == picked);
        if (index < 0) return false;
        CompulsionRules.ChooseCommandOrder(caster, Orders[index].Order);
        return true;
    }

    private static async Task<bool> ChooseTreasure(SpellCastAction execution, ICharacter caster, ICharacter? target,
        BattleGrid grid, TileChooser? chooseTile)
    {
        if (chooseTile == null) return true;
        var tiles = TilesInRange(caster, ReachSpellRules.GetRangeFeet(caster, execution), grid)
            .Where(t => grid.GetTile(t) is { IsBlocked: false }).ToList();
        if (tiles.Count == 0) return true;
        var tile = await chooseTile(caster, target, tiles);
        if (tile == null) return false;
        CompulsionRules.ChooseTreasurePoint(caster, tile.Value);
        return true;
    }

    private static async Task<bool> ChooseSummon(SummonSpellBehavior summon, SpellCastAction execution, ICharacter caster,
        BattleGrid grid, TileChooser? chooseTile)
    {
        var request = summon.Request(caster, execution);
        var options = request.Options.OrderByDescending(o => o.Level).ThenBy(o => o.Name, StringComparer.Ordinal)
            .Take(MaxSummonOptions).ToList();
        if (options.Count == 0) return true;
        var candidate = options[0];
        if (options.Count > 1)
        {
            var labels = options.Select(o => $"{PF2e.Import.OwnNames.Creature(o.Name)}, level {o.Level}").ToArray();
            var picked = await execution.RequireRuntime(caster).Choices.RequestOption(caster, execution.ActionName, labels);
            int index = Array.IndexOf(labels, picked);
            if (index < 0) return false;
            candidate = options[index];
        }
        var definition = SummonCreatures.Resolve(candidate);
        if (definition == null) return true;
        SummonArt.Request(candidate);
        PF2eVec? square = null;
        if (chooseTile != null)
        {
            int width = CreatureSizeHelper.GetTileWidth(definition.StatBlock.CreatureSize);
            var squares = SummonSelection.Squares(caster, request.RangeFeet, width, grid: grid);
            if (squares.Count > 0)
            {
                square = await chooseTile(caster, null, squares);
                if (square == null) return false;
            }
        }
        SummonSelection.Queue(caster, new SummonPick { Slug = candidate.Slug, Position = square });
        return true;
    }

    /// <summary>Stage the wall from tile picks under its <see cref="SpellWallCastAction.ShapeAt"/> rules.
    /// Only legal squares are offered, so the placement passes <see cref="SpellWallCastAction.Validate"/>.</summary>
    private static async Task<bool> StageWall(SpellWallCastAction wall, ICharacter caster, BattleGrid grid, TileChooser? chooseTile)
    {
        var rules = wall.ShapeAt(wall.GetPlannedCastRank(caster));
        if (rules == null || chooseTile == null) return true;
        int range = ReachSpellRules.GetRangeFeet(caster, wall);
        var inRange = TilesInRange(caster, range, grid);
        string? Invalid(SpellWallPlacement p) => SpellWallCastAction.Validate(rules, p, caster, range, grid);

        SpellWallPlacement? placement = null;
        switch (rules.Shape)
        {
            case SpellWallShape.Square:
                if (await Pick(inRange.Where(t => Invalid(SpellWallPlacement.OfTiles(new[] { t })) == null)) is { } square)
                    placement = SpellWallPlacement.OfTiles(new[] { square });
                break;
            case SpellWallShape.LargeStructures:
                var corners = new List<PF2eVec>();
                while (rules.MaxCount <= 0 || corners.Count < Math.Max(1, rules.MaxCount))
                {
                    var next = await Pick(inRange.Where(t => !corners.Contains(t)
                        && Invalid(SpellWallPlacement.OfTiles(corners.Append(t))) == null));
                    if (next == null) break;
                    corners.Add(next.Value);
                    if (rules.MaxCount <= 0) break;
                }
                if (corners.Count > 0) placement = SpellWallPlacement.OfTiles(corners);
                break;
            case SpellWallShape.Edges:
                if (await Pick(inRange) is not { } start) break;
                var side = await wall.RequireRuntime(caster).Choices.RequestOption(caster, wall.ActionName, Sides.Select(s => s.Label).ToArray());
                int sideIndex = Array.FindIndex(Sides, s => s.Label == side);
                if (sideIndex < 0) break;
                for (int count = Math.Max(1, rules.MaxLengthFeet / PF2eRules.FeetPerTile); count >= 1 && placement == null; count--)
                {
                    var line = SpellWallPlacement.EdgeLine(start, Sides[sideIndex].Side, count);
                    if (Invalid(line) == null) placement = line;
                }
                break;
            default:
                if (await Pick(inRange.Where(t => Invalid(SpellWallPlacement.OfTiles(new[] { t })) == null)) is not { } from) break;
                if (await Pick(inRange.Where(t => Invalid(SpellWallPlacement.TileLine(from, t)) == null)) is { } to)
                    placement = SpellWallPlacement.TileLine(from, to);
                break;
        }
        if (placement == null) return false;
        if (Invalid(placement) is { } reason)
        {
            wall.RequireRuntime(caster).Events.Log($"{wall.ActionName}: {reason}", CombatLogSeverity.Info);
            return false;
        }
        wall.Placement = placement;
        return true;

        Task<PF2eVec?> Pick(IEnumerable<PF2eVec> tiles)
        {
            var list = tiles.ToList();
            return list.Count == 0 ? Task.FromResult<PF2eVec?>(null) : chooseTile(caster, null, list);
        }
    }

    /// <summary>Board squares within <paramref name="rangeFeet"/> of the caster (touch counts as adjacent).</summary>
    private static List<PF2eVec> TilesInRange(ICharacter caster, int rangeFeet, BattleGrid grid)
    {
        int reach = Math.Max(1, rangeFeet / PF2eRules.FeetPerTile);
        var tiles = new List<PF2eVec>();
        var origin = caster.GridPosition;
        int width = Math.Max(1, caster.TileWidth);
        for (int x = origin.x - reach; x <= origin.x + reach + width; x++)
        for (int y = origin.y - reach; y <= origin.y + reach + width; y++)
        {
            var tile = new PF2eVec(x, y);
            if (grid.GetTile(tile) == null) continue;
            if (AreaCalculator.GetPF2eDistance(origin, width, tile, 1) > reach) continue;
            tiles.Add(tile);
        }
        return tiles;
    }
}
