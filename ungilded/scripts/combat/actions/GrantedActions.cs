using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Spellcasting.Compulsion;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Commands that exist only while a spell or compulsion lasts: Sustain each sustained spell,
/// Dismiss each dismissable effect or summon, the actions a spell grants (Lashing Rope, Belch
/// Smoke, Armor Up!, an aura's Sustain and Dismiss), the actions a compulsion grants (Drop Prone,
/// Hand Over an Item), and reaction spells with a host trigger (Air Bubble). The list is rebuilt
/// from the rules on every query; an id names one offer until the list changes.
/// </summary>
internal sealed partial class GrantedActions
{
    /// <summary>Every id this class issues starts with it.</summary>
    internal const string Prefix = "granted:";

    private const string SpellGrantFeature = "spell-grant-";
    private const string CompulsionFeature = "compulsion-";

    private enum Targeting { Self, Creature, Area, Tile }

    private sealed record Offer(string Id, string Name, BaseAction Action, Targeting Aim)
    {
        public ActionMenuGroup Group { get; init; } = ActionMenuGroup.Spells;
        public bool Pinned { get; init; }
        public string Description { get; init; } = "";
        /// <summary>Creature offers: whether the creature is a legal target.</summary>
        public Func<ICharacter, bool> TargetOk { get; init; } = _ => false;
        /// <summary>Tile offers: the squares the player may pick.</summary>
        public Func<IEnumerable<PF2eVec>> Tiles { get; init; } = Array.Empty<PF2eVec>;
        /// <summary>Tile offers: the squares the action takes in wherever it is aimed. Null for the picked square alone.</summary>
        public Func<List<PF2eVec>>? Covers { get; init; }
        /// <summary>True for a menu command that is not an action in the fight; it adds no log line.</summary>
        public bool Quiet { get; init; }
        /// <summary>Why the offer cannot be used now, before targets are counted. Null when it can.</summary>
        public Func<string?> Blocked { get; init; } = () => null;
        public required Func<ICharacter?, AreaTargetResult?, Task<ActionExecutionResult>> Run { get; init; }
    }

    private readonly BattleGrid _grid;
    private readonly BattleEventEmitter _events;

    internal GrantedActions(BattleGrid grid, BattleEventEmitter events)
    {
        _grid = grid;
        _events = events;
    }

    internal static bool IsGranted(string id) => id.StartsWith(Prefix, StringComparison.Ordinal);

    /// <summary>The runner's runtime, else the encounter that registered <paramref name="actor"/>.</summary>
    private EncounterRuntime? Encounter(ICharacter actor) => _events.Runtime ?? EncounterRuntime.Of(actor);

    // ---------------------------------------------------------------- Queries

    internal List<SkillEntryView> GetEntries(ICharacter actor)
    {
        var list = new List<SkillEntryView>();
        int actions = actor.Actions?.TotalActionsRemaining ?? 0;
        foreach (var offer in Offers(actor))
        {
            int cost = Cost(actor, offer.Action);
            string? reason = CompulsionRules.Restriction(actor, offer.Action)
                ?? (cost > actions ? CombatantQuery.NeedsActionsReason(cost, actions) : null)
                ?? offer.Blocked();
            var plan = PlanFor(actor, offer);
            if (reason == null && offer.Aim != Targeting.Self && plan.Tiles.Count == 0) reason = SpellEntryFactory.NoTargetReason;
            list.Add(new SkillEntryView
            {
                ActionId = offer.Id, Name = offer.Name, IsCharacterAbility = true,
                Group = offer.Group, Pinned = offer.Pinned,
                ActionCost = cost, CostText = cost > 0 ? $"{cost}a" : offer.Action.IsReaction ? "Reaction" : "Free",
                Targeting = plan.Kind, Castable = reason == null,
                Description = offer.Description, UnavailableReason = reason ?? "",
            });
        }
        return list;
    }

    internal TargetingPlan GetTargets(ICharacter actor, string id)
        => Offers(actor).FirstOrDefault(o => o.Id == id) is { } offer ? PlanFor(actor, offer) : new TargetingPlan();

    private TargetingPlan PlanFor(ICharacter actor, Offer offer)
    {
        switch (offer.Aim)
        {
            case Targeting.Creature:
                var plan = new TargetingPlan { Kind = TargetingKind.SingleAny };
                foreach (var creature in Encounter(actor)?.World.Registry?.All ?? (IReadOnlyList<ICharacter>)Array.Empty<ICharacter>())
                    if (creature.Health?.IsDead == false && offer.TargetOk(creature)
                        && CompulsionRules.Restriction(actor, offer.Action, creature) == null && offer.Action.CanPerform(actor, creature))
                        plan.Add(creature);
                return plan;
            case Targeting.Area:
                var area = new TargetingPlan { Kind = TargetingKind.AreaAim };
                int range = Math.Max(1, (offer.Action.Area?.RangeInFeet ?? 0) / PF2eRules.FeetPerTile);
                bool corner = offer.Action.Area?.Type == AreaType.Burst;
                int reach = range + (corner ? actor.TileWidth : 0);
                for (int dx = -reach; dx <= reach; dx++)
                for (int dy = -reach; dy <= reach; dy++)
                {
                    var tile = new PF2eVec(actor.GridPosition.x + dx, actor.GridPosition.y + dy);
                    if (!corner) { if (_grid.GetTile(tile) != null) area.Tiles.Add(tile); continue; }
                    // A burst starts at a grid intersection within range that touches the board.
                    if (AreaTemplates.DistanceToCorner(actor.GridPosition, actor.TileWidth, actor.AltitudeFeet, tile) <= range
                        && AreaTemplates.CornerSquares(tile).Any(s => _grid.GetTile(s) != null))
                        area.Tiles.Add(tile);
                }
                return area;
            case Targeting.Tile:
                var tiles = new TargetingPlan { Kind = TargetingKind.AreaAim };
                foreach (var tile in offer.Tiles())
                    if (_grid.GetTile(tile) != null) tiles.Tiles.Add(tile);
                return tiles;
            default:
                return new TargetingPlan { Kind = TargetingKind.SelfArea };
        }
    }

    /// <summary>True when the offer aims a burst, whose aim point is a grid intersection.</summary>
    internal bool AimsAtCorner(ICharacter actor, string id)
        => Offers(actor).FirstOrDefault(o => o.Id == id) is { Aim: Targeting.Area, Action.Area.Type: AreaType.Burst };

    /// <summary>The squares the offer's area covers when aimed at <paramref name="origin"/>.</summary>
    internal List<PF2eVec> GetAreaTiles(ICharacter actor, string id, PF2eVec origin)
        => Offers(actor).FirstOrDefault(o => o.Id == id) switch
        {
            { Aim: Targeting.Area, Action.Area: { } area } => AreaCalculator.GetAreaTiles(actor.GridPosition, origin, area, PF2e.Mounted.MountedRules.OccupiedSpace(actor).Width),
            { Aim: Targeting.Tile, Covers: { } covers } => covers(),
            { Aim: Targeting.Tile } => new List<PF2eVec> { origin },
            _ => new List<PF2eVec>(),
        };

    // ---------------------------------------------------------------- Commands

    /// <summary>Use the offer <paramref name="id"/>: at once, at the creature on <paramref name="tile"/>,
    /// or with its area aimed at <paramref name="tile"/>.</summary>
    internal async Task<ActionExecutionResult> Execute(ICharacter actor, string id, PF2eVec? tile)
    {
        if (Offers(actor).FirstOrDefault(o => o.Id == id) is not { } offer) return ActionExecutionResult.Rejected;
        if (offer.Blocked() != null) return ActionExecutionResult.Rejected;
        ICharacter? target = null;
        AreaTargetResult? area = null;
        if (offer.Aim != Targeting.Self)
        {
            var plan = PlanFor(actor, offer);
            if (tile is not { } aim || !plan.Tiles.Contains(aim)) return ActionExecutionResult.Rejected;
            if (offer.Aim == Targeting.Creature) target = Shared.At(aim, plan.Creatures.Contains);
            else if (offer.Aim == Targeting.Tile) area = TileAt(aim);
            else area = AreaAt(actor, offer.Action.Area!, aim);
            if (offer.Aim == Targeting.Creature && target == null) return ActionExecutionResult.Rejected;
        }
        if (CompulsionRules.Restriction(actor, offer.Action, target) != null) return ActionExecutionResult.Rejected;

        var from = actor.GridPosition;
        var result = await offer.Run(target, area);
        if (result == ActionExecutionResult.Rejected) return result;
        if (result == ActionExecutionResult.Completed && !offer.Action.IsReaction && !offer.Quiet)
            await _events.Emit(new BattleEvent
            {
                Type = BattleEventType.ActionUsed, Source = actor, Target = target, Extra = SpellCastKeys.For(offer.Action),
                Description = target != null && target != actor ? $"{actor.Name} uses {offer.Name} on {target.Name}" : $"{actor.Name} uses {offer.Name}",
            });
        await _events.EmitPositionSync(actor, from);
        return result;
    }

    /// <summary>Which creature a shared square means.</summary>
    internal SharedSquares Shared { get => _shared ??= new SharedSquares(_grid); init => _shared = value; }
    private SharedSquares? _shared;

    private AreaTargetResult AreaAt(ICharacter actor, AreaDefinition definition, PF2eVec origin)
    {
        var tiles = AreaCalculator.GetAreaTiles(actor.GridPosition, origin, definition, PF2e.Mounted.MountedRules.OccupiedSpace(actor).Width);
        var result = new AreaTargetResult { Origin = origin, AffectedTiles = tiles, AreaType = definition.Type };
        var seen = new HashSet<ICharacter>();
        foreach (var occupant in tiles.SelectMany(tile => _grid.OccupantsAt(tile)))
            if (occupant.Health?.IsDead == false && seen.Add(occupant))
                result.AffectedCharacters.Add(occupant);
        AddRiders(result, actor);
        return result;
    }

    /// <summary>An area that covers a mount covers its rider. The actor counts when the area covers its own space.</summary>
    internal static void AddRiders(AreaTargetResult area, ICharacter? actor)
        => PF2e.Mounted.MountedRules.AddRiders(area.AffectedCharacters, actor != null && area.AffectedTiles.Contains(actor.GridPosition) ? null : actor);

    /// <summary>One picked square, with the creature standing on it.</summary>
    private AreaTargetResult TileAt(PF2eVec tile)
    {
        var result = new AreaTargetResult { Origin = tile, AffectedTiles = new List<PF2eVec> { tile } };
        if (Shared.At(tile) is { Health.IsDead: false } occupant) result.AffectedCharacters.Add(occupant);
        return result;
    }

    private static int Cost(ICharacter actor, BaseAction action) => action.IsReaction ? 0 : action.CostNow(actor).ActionCount;

    /// <summary>Run an engine action and report its outcome. An action without explicit outcomes
    /// counts as completed when it spent an action.</summary>
    private static async Task<ActionExecutionResult> RunAsync(BaseAction action, ICharacter actor, ICharacter? target, AreaTargetResult? area)
    {
        if (area != null) return await action.ExecuteAreaWithResultAsync(actor, area);
        if (action.SupportsExplicitExecutionResults) return await action.ExecuteWithResultAsync(actor, target!);
        int before = actor.Actions?.TotalActionsRemaining ?? 0;
        await action.ExecuteAsync(actor, target!);
        return (actor.Actions?.TotalActionsRemaining ?? 0) < before ? ActionExecutionResult.Completed : ActionExecutionResult.Rejected;
    }

    private static string? Validation(BaseAction action, ICharacter actor)
    {
        if (action.CanPerform(actor)) return null;
        string message = action.GetValidationErrorMessage(actor);
        return string.IsNullOrEmpty(message) || message == "Action cannot be performed" ? "Requirements are not met" : message;
    }
}
