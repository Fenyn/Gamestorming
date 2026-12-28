using System;
using System.Linq;
using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Spellcasting;
using PF2e.Utilities;
using PF2e.Spellcasting.Summoning.Extra;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Query + command surface for the preset spell layer. The command side mirrors
/// AITurnExecutor.ExecuteSpell EXACTLY (SpellCast event before the cast, subscribe to the runner
/// channel's SpellResolved for the duration, emit DamageDealt/Healed from the
/// resolved per-target outcomes) so player and AI casts animate identically. The rules never run
/// twice — the SpellCastAction owns cost + slot consumption.
/// </summary>
internal sealed class SpellActions
{
    private readonly BattleGrid _grid;
    private readonly BattleEventEmitter _events;

    /// <summary>
    /// Spell lookup by id. Injected so the executor never names a content source: today
    /// <c>CombatSession</c> hands it <c>PresetSpells.Get</c>; a later content pack or a test double
    /// supplies its own without a change here. Null ids and unknown ids return null.
    /// </summary>
    private readonly Func<string, SpellCastAction?> _resolveSpell;

    internal SpellActions(
        BattleGrid grid, BattleEventEmitter events, Func<string, SpellCastAction?> resolveSpell)
    {
        _grid = grid;
        _events = events;
        _resolveSpell = resolveSpell;
    }

    /// <summary>The last forecast at several creatures, reused while the same ones stay in the aim.</summary>
    private Forecast? _forecast;
    private string _forecastKey = "";
    private ICharacter[] _forecastFor = Array.Empty<ICharacter>();

    /// <summary>Drop the reused forecast: an aim ended or an action ran, so its numbers may be old.</summary>
    internal void ForgetPreviews() => _forecast = null;

    /// <summary>A forecast for each of <paramref name="targets"/>, led by the one for <paramref name="shown"/>.</summary>
    internal Forecast? GetCreaturesPreview(ICharacter caster, string spellId, int variantIndex, IReadOnlyList<ICharacter> targets,
        ICharacter? shown = null)
    {
        if (targets.Count == 0 || Find(caster, spellId) is not { } spell) return null;
        var variant = ResolveVariant(caster, spell, variantIndex);
        if (targets.Count == 1) return ForecastBuilder.Spell(caster, targets[0], spell, variant);
        int lead = 0;
        for (int i = 0; i < targets.Count; i++)
            if (targets[i] == shown) lead = i;
        string key = $"{caster.UniqueId}|{spellId}|{variantIndex}";
        bool same = _forecast != null && key == _forecastKey && targets.SequenceEqual(_forecastFor);
        if (same && _forecast!.TargetId == targets[lead].UniqueId) return _forecast;
        var each = same ? _forecast!.Targets
            : targets.Select(t => ForecastBuilder.Spell(caster, t, spell, variant)).ToArray();
        (_forecastKey, _forecastFor) = (key, targets.ToArray());
        return _forecast = ForecastBuilder.Group(each, lead);
    }

    // ---------------------------------------------------------------- Queries

    /// <summary>Every castable spell / cost-variant for the action bar, with UI-facing text + gating.</summary>
    internal List<SpellEntryView> GetSpellEntries(ICharacter character)
        => SpellEntryFactory.GetSpellEntries(character,
            (spellId, variantIndex) => GetSpellTargets(character, spellId, variantIndex));

    /// <summary>The tiles a spell (variant) may be aimed at, plus how the interaction should behave.</summary>
    internal TargetingPlan GetSpellTargets(ICharacter caster, string spellId, int variantIndex)
    {
        var spell = Find(caster, spellId);
        if (spell == null) return new TargetingPlan();

        var variant = ResolveVariant(caster, spell, variantIndex);
        return GetExecutionTargets(caster, spell, variant);
    }

    internal TargetingPlan GetExecutionTargets(ICharacter caster, SpellCastAction spell, SpellCostVariant? variant = null)
    {
        variant ??= spell.ActiveVariant;
        var kind = ExecutionKind(caster, spell, variant);
        int targetCount = PlannedMaxTargets(caster, spell, variant);
        var plan = new TargetingPlan { Kind = kind, MaxTargets = Math.Max(1, targetCount) };

        switch (kind)
        {
            case TargetingKind.SingleAny:
                var execution = spell.CreateExecution(variant);
                foreach (var t in AnyInRange(caster, spell, variant))
                    if (execution.CanPerform(caster, t)) plan.Add(t);
                break;
            // A creature the cast would refuse is not offered (a fascinated caster's spell at a creature that is not the subject).
            case TargetingKind.MultiAny:
                var multi = Judge(spell, variant);
                foreach (var t in AnyInRange(caster, spell, variant).Where(t => SpellLineOfEffect.Reaches(caster, spell, t)))
                    if (multi.CanPerform(caster, t)) plan.Add(t);
                break;
            case TargetingKind.SingleEnemy:
            case TargetingKind.MultiEnemy:
                var hostile = Judge(spell, variant);
                foreach (var t in Reachable(caster, spell, variant, enemies: true))
                    if (hostile.CanPerform(caster, t)) plan.Add(t);
                break;

            case TargetingKind.SingleAlly:
            case TargetingKind.MultiAlly:
                var friendly = Judge(spell, variant);
                foreach (var t in Reachable(caster, spell, variant, enemies: false))
                    if (friendly.CanPerform(caster, t)) plan.Add(t);
                break;

            case TargetingKind.AreaAim:
                foreach (var t in GetAreaOriginTiles(caster, spell, variant))
                    plan.Tiles.Add(t);
                break;

            case TargetingKind.SquaresAim:
                var squares = ContiguousSquares.AreaOf(spell, variant)!;
                plan = new TargetingPlan { Kind = kind, SquareCount = squares.SquareCount };
                var aiming = spell.CreateExecution(variant);
                int reach = RangeTiles(caster, spell, variant) + caster.TileWidth;
                var at = caster.GridPosition;
                for (int dx = -reach; dx <= reach; dx++)
                for (int dy = -reach; dy <= reach; dy++)
                {
                    var tile = new PF2eVec(at.x + dx, at.y + dy);
                    if (_grid.GetTile(tile) != null && ContiguousSquares.Allows(caster, aiming, aiming.ActiveVariant, tile))
                        plan.Tiles.Add(tile);
                }
                break;

            case TargetingKind.SelfArea:
                break; // cast fires immediately, no tile selection
        }
        return plan;
    }

    /// <summary>The forecast for the creatures standing on the chosen squares, or null when none stand there.</summary>
    internal Forecast? GetSquaresPreview(ICharacter caster, string spellId, int variantIndex, IReadOnlyCollection<PF2eVec> squares)
    {
        var spell = Find(caster, spellId);
        if (spell == null || squares.Count == 0) return null;
        return GetCreaturesPreview(caster, spellId, variantIndex, SquaresResult(squares).AffectedCharacters);
    }

    private SpellCastAction? Find(ICharacter caster, string spellId)
        => StaffSpells.IsStaffId(spellId) ? StaffSpells.Find(caster, spellId)
            : caster.Spellcasting?.Cantrips.Concat(caster.Spellcasting.GetCastableLeveledSpells()).OfType<SpellCastAction>()
                .FirstOrDefault(s => s.SpellId == spellId) ?? _resolveSpell(spellId);

    /// <summary>The chosen squares as a cast area: the first square is the origin, each living ground occupant counts once.</summary>
    private AreaTargetResult SquaresResult(IReadOnlyCollection<PF2eVec> squares)
    {
        var tiles = squares.ToList();
        var result = new AreaTargetResult { Origin = tiles.Count > 0 ? tiles[0] : default, AffectedTiles = tiles, AreaType = AreaType.Squares };
        var seen = new HashSet<ICharacter>();
        foreach (var occ in tiles.SelectMany(tile => _grid.OccupantsAt(tile)))
            if (occ.Health?.IsDead == false && seen.Add(occ))
                result.AffectedCharacters.Add(occ);
        GrantedActions.AddRiders(result, null);
        return result;
    }

    /// <summary>
    /// Candidate aim points for an area template. A burst starts at a grid intersection within range that the caster can
    /// place it at; the point is the corner's coordinate (the minimum corner of that square). A cube starts on a square
    /// within range that the caster can place it on (line of effect, no wall in it). A cone or line takes any board tile
    /// near the caster outside its space: a tile next to the space is the first square, a farther one sets the direction.
    /// </summary>
    internal List<PF2eVec> GetAreaOriginTiles(ICharacter caster, string spellId, int variantIndex = -1)
    {
        var spell = Find(caster, spellId);
        var variant = ResolveVariant(caster, spell, variantIndex);
        return spell == null ? new() : GetAreaOriginTiles(caster, spell, variant);
    }

    private List<PF2eVec> GetAreaOriginTiles(ICharacter caster, SpellCastAction spell, SpellCostVariant? variant)
    {
        var result = new List<PF2eVec>();
        var area = AreaFor(caster, spell, variant);
        if (spell == null || area == null) return result;
        var execution = spell.CreateExecution(variant);

        bool placed = AreaLineOfEffect.IsPlaced(area.Type) && ReachSpellRules.GetRangeKind(spell, variant) == SpellRangeKind.Distance;
        bool corner = area.Type == AreaType.Burst;
        int reach = placed
            ? ReachSpellRules.GetRangeFeet(caster, spell, variant) / MovementActions.FeetPerTile + caster.TileWidth + 1
            : System.Math.Max(area.SizeInTiles, 3) + caster.TileWidth;
        var origin = caster.GridPosition;
        var space = CreatureSizeHelper.GetOccupiedTiles(origin, caster.TileWidth);
        for (int dx = -reach; dx <= reach; dx++)
        for (int dy = -reach; dy <= reach; dy++)
        {
            var tile = new PF2eVec(origin.x + dx, origin.y + dy);
            if (corner ? !TouchesBoard(tile) : _grid.GetTile(tile) == null) continue;
            if (execution is ISpellAreaOriginRequirement requirement && !requirement.CanTargetAreaOrigin(caster, tile)) continue;
            if (placed ? !PF2e.RuleEvents.Features.SpellRelayRules.IsWithinRange(caster, spell, tile, variant)
                    || !AreaLineOfEffect.CanPlaceAt(caster, spell, tile, area.Type)
                : space.Contains(tile)) continue;
            result.Add(tile);
        }
        return result;
    }

    /// <summary>True when a square of the board touches <paramref name="corner"/>.</summary>
    private bool TouchesBoard(PF2eVec corner)
    {
        foreach (var square in AreaTemplates.CornerSquares(corner))
            if (_grid.GetTile(square) != null) return true;
        return false;
    }

    /// <summary>The tiles an area template covers when aimed at <paramref name="origin"/> (for hover preview).
    /// Squares the area's start has no line of effect to are left out. A cone or line aims at <paramref name="point"/>
    /// when given (the pointer's ground point), else at the centre of <paramref name="origin"/>.</summary>
    internal List<PF2eVec> GetAreaTemplateTiles(ICharacter caster, string spellId, PF2eVec origin, int variantIndex = -1,
        PF2e.Vector2? point = null)
    {
        var spell = Find(caster, spellId);
        var area = AreaFor(caster, spell, ResolveVariant(caster, spell, variantIndex));
        if (area == null) return new List<PF2eVec>();
        return AreaTiles(caster, area, origin, point, out _);
    }

    /// <summary>True when the spell's area is a cone or line, aimed at the pointer's exact point.</summary>
    internal bool AimsAtPoint(ICharacter caster, string spellId, int variantIndex = -1)
    {
        var spell = Find(caster, spellId);
        return AreaFor(caster, spell, ResolveVariant(caster, spell, variantIndex))?.Type is AreaType.Cone or AreaType.Line;
    }

    /// <summary>The squares <paramref name="area"/> covers at <paramref name="origin"/>, a cone or line aimed at
    /// <paramref name="point"/> (else the centre of <paramref name="origin"/>), with that exact aim.</summary>
    private static List<PF2eVec> AreaTiles(ICharacter caster, AreaDefinition area, PF2eVec origin, PF2e.Vector2? point, out AreaAim? aim)
    {
        aim = AreaTemplates.DefaultAim(caster.GridPosition, caster.TileWidth,
            point is { } p && AreaTemplates.SquareOf(p).Equals(origin) ? p : AreaTemplates.CentreOf(origin), area);
        return aim is { } exact
            ? AreaCalculator.GetAreaTiles(caster.GridPosition, exact, area, PF2e.Mounted.MountedRules.OccupiedSpace(caster).Width)
            : AreaCalculator.GetAreaTiles(caster.GridPosition, origin, area, PF2e.Mounted.MountedRules.OccupiedSpace(caster).Width);
    }

    /// <summary>True when the spell's area is a burst, so its aim point is a grid intersection rather than a square.</summary>
    internal bool AimsAtCorner(ICharacter caster, string spellId, int variantIndex = -1)
    {
        var spell = Find(caster, spellId);
        return AreaFor(caster, spell, ResolveVariant(caster, spell, variantIndex))?.Type == AreaType.Burst;
    }

    /// <summary>The shape a cast covers: an aimed area variant's (Pillar of Water), else the spell's. Null when neither has one.</summary>
    private static AreaDefinition? AreaFor(ICharacter caster, SpellCastAction? spell, SpellCostVariant? variant)
    {
        var area = spell == null ? null : SpellshapeRules.GetEffectiveArea(caster, spell, variant);
        return area?.HasArea == true ? area : null;
    }

    // ---------------------------------------------------------------- Commands

    /// <summary>The forecast for the creature on <paramref name="aim"/> (or the first one the area covers), with
    /// a forecast for every creature the cast affects.</summary>
    internal Forecast? GetTargetPreview(ICharacter caster, string spellId, int variantIndex, PF2eVec aim, PF2e.Vector2? point = null)
    {
        var plan = GetSpellTargets(caster, spellId, variantIndex);
        if (!plan.Tiles.Contains(aim)) return null;
        var spell = Find(caster, spellId);
        if (spell == null) return null;
        var targets = KindOf(spell, ResolveVariant(caster, spell, variantIndex)) == TargetingKind.AreaAim
            ? BuildAreaResult(caster, spell, ResolveVariant(caster, spell, variantIndex), aim, point).AffectedCharacters
            : new List<ICharacter>();
        if (targets.Count == 0 && Shared.At(aim, plan.Creatures.Contains) is { } target
            && KindOf(spell, ResolveVariant(caster, spell, variantIndex)) != TargetingKind.AreaAim) targets.Add(target);
        var living = targets.Where(t => t.Health?.IsAlive == true).ToList();
        if (living.Count == 0) return null;
        var shown = living.FirstOrDefault(t => t.GridPosition.Equals(aim) || Shared.At(aim) == t);
        return GetCreaturesPreview(caster, spellId, variantIndex, living, shown);
    }

    /// <summary>
    /// Cast a preset spell. <paramref name="aim"/> is the clicked target tile (single/multi), the area
    /// origin (AreaAim), or null (SelfArea). <paramref name="squares"/> are the chosen squares (SquaresAim).
    /// Mirrors AITurnExecutor.ExecuteSpell's emission pattern.
    /// </summary>
    /// <param name="point">The exact point a cone or line aims at (the pointer's ground point); null aims at the centre of <paramref name="aim"/>.</param>
    internal async Task<ActionExecutionResult> ExecuteCast(ICharacter caster, string spellId, int variantIndex, PF2eVec? aim,
        IReadOnlyList<ICharacter>? selectedTargets = null, int? slotRank = null, IReadOnlyList<PF2eVec>? squares = null,
        PF2e.Vector2? point = null)
    {
        var spell = Find(caster, spellId);
        if (spell?.Spell == null) return ActionExecutionResult.Rejected;

        var variant = ResolveVariant(caster, spell, variantIndex);
        spell = spell.CreateExecution(variant);
        if (variantIndex >= 0 && variant == null) return ActionExecutionResult.Rejected;
        return await ExecuteExecution(caster, spell, aim, selectedTargets, slotRank, squares, point);
    }

    internal async Task<ActionExecutionResult> ExecuteExecution(ICharacter caster, SpellCastAction spell, PF2eVec? aim,
        IReadOnlyList<ICharacter>? selectedTargets = null, int? slotRank = null, IReadOnlyList<PF2eVec>? squares = null,
        PF2e.Vector2? point = null)
    {
        if (slotRank.HasValue) spell.RequestedSlotRank = slotRank;
        var variant = spell.ActiveVariant;
        var kind = ExecutionKind(caster, spell, variant);
        var channel = _events.Channel;
        SpellContext? resolved = null;
        void Capture(SpellCompletionEvent e)
        {
            if (e.Caster == caster && ReferenceEquals(e.Context?.SourceAction, spell)) resolved = e.Context;
        }
        try
        {
            // Every query and await uses this cast's execution, never the shared preparation.
            ICharacter? primary = aim.HasValue && (kind == TargetingKind.SingleEnemy
                || kind == TargetingKind.SingleAlly || kind == TargetingKind.SingleAny || IsMulti(kind))
                ? Shared.At(aim.Value, t => GetExecutionTargets(caster, spell, variant).Creatures.Contains(t))
                : null;

            List<ICharacter>? targets = null;
            if (IsMulti(kind))
            {
                targets = selectedTargets != null ? new List<ICharacter>(selectedTargets)
                    : primary != null ? new List<ICharacter> { primary } : new List<ICharacter>();
                var legal = new HashSet<ICharacter>(kind == TargetingKind.MultiAny
                    ? AnyInRange(caster, spell, variant).Where(t => SpellLineOfEffect.Reaches(caster, spell, t))
                    : Reachable(caster, spell, variant, enemies: kind == TargetingKind.MultiEnemy));
                var seen = new HashSet<ICharacter>();
                if (targets.Count == 0 || targets.Count > Math.Max(1, PlannedMaxTargets(caster, spell, variant))
                    || targets.Exists(t => !legal.Contains(t) || t.Health?.IsAlive != true
                        || !_grid.OccupantsAt(t.GridPosition).Contains(t) || !spell.EffectiveAllowDuplicateTargets && !seen.Add(t)))
                    return ActionExecutionResult.Rejected;
                primary = targets[0];
            }

            if (kind == TargetingKind.AreaAim && !aim.HasValue) return ActionExecutionResult.Rejected;
            if (kind == TargetingKind.SquaresAim && (squares == null
                || ContiguousSquares.Problem(caster, spell, variant, ContiguousSquares.AreaOf(spell, variant), squares) != null))
                return ActionExecutionResult.Rejected;
            if (!spell.CanPerform(caster, primary)) return ActionExecutionResult.Rejected;
            if (PF2e.Spellcasting.Compulsion.CompulsionRules.Restriction(caster, spell, primary) != null)
                return ActionExecutionResult.Rejected;
            if (!await SpellCastChoices.PrepareAsync(spell, caster, primary, _grid, TileChooser))
            {
                PF2e.Spellcasting.Summoning.SummonSelection.ClearQueued(caster);
                return ActionExecutionResult.Rejected;
            }

            var shown = new BattleEvent
            {
                Type = BattleEventType.SpellCast,
                Source = caster,
                Target = primary,
                Description = $"{caster.Name} casts {spell.ActionName}",
                Extra = SpellCastKeys.For(spell, targets, aim)
            };
            bool carried = primary != null && (targets?.Count ?? 1) == 1 && CarrierDelivery.Carries(caster, spell, primary);
            if (carried) spell.CarrierArrived = () => _events.Emit(shown);
            else await _events.Emit(shown);

            channel.SpellResolved += Capture;
            ActionExecutionResult result;
            switch (kind)
            {
                case TargetingKind.SelfArea when spell is PF2e.Spellcasting.Walls.SpellWallCastAction { Placement: { IsEmpty: false } placement }
                    && (spell.RequiresAreaTarget || spell.Area?.HasArea == true):
                    result = await spell.ExecuteAreaWithResultAsync(caster, PlacementArea(spell, placement));
                    break;
                case TargetingKind.SelfArea:
                    result = await spell.ExecuteWithResultAsync(caster, null);
                    break;
                case TargetingKind.MultiEnemy:
                case TargetingKind.MultiAlly:
                case TargetingKind.MultiAny:
                    result = await spell.ExecuteMultiTargetWithResultAsync(caster, targets!);
                    break;
                case TargetingKind.AreaAim:
                    result = await spell.ExecuteAreaWithResultAsync(caster, BuildAreaResult(caster, spell, variant, aim!.Value, point));
                    break;
                case TargetingKind.SquaresAim:
                    result = await spell.ExecuteAreaWithResultAsync(caster, SquaresResult(squares!));
                    break;
                default:
                    result = await spell.ExecuteWithResultAsync(caster, primary);
                    break;
            }
            await EmitSpellOutcomes(caster, resolved);
            if (carried) await CarrierDelivery.ReturnAsync(caster);
            return result;
        }
        finally
        {
            channel.SpellResolved -= Capture;
            spell.ClearVariant();
            if (slotRank.HasValue) spell.RequestedSlotRank = null;
        }
    }

    /// <summary>Which creature a shared square means.</summary>
    internal SharedSquares Shared { get => _shared ??= new SharedSquares(_grid); init => _shared = value; }
    private SharedSquares? _shared;

    /// <summary>Picks a square for a staged cast. The executor forwards the board's tile pick.</summary>
    internal TileChooser? TileChooser { get; set; }

    /// <summary>The area a staged wall covers, for a wall spell cast as an area.</summary>
    private AreaTargetResult PlacementArea(SpellCastAction spell, PF2e.Spellcasting.Walls.SpellWallPlacement placement)
    {
        var tiles = placement.AllSquares().ToList();
        var result = new AreaTargetResult { Origin = tiles[0], AffectedTiles = tiles };
        if (spell.Area != null) result.AreaType = spell.Area.Type;
        var seen = new HashSet<ICharacter>();
        foreach (var occ in tiles.SelectMany(tile => _grid.OccupantsAt(tile)))
            if (occ.Health?.IsDead == false && seen.Add(occ))
                result.AffectedCharacters.Add(occ);
        GrantedActions.AddRiders(result, null);
        return result;
    }

    private Task EmitSpellOutcomes(ICharacter caster, SpellContext? resolved)
        => SpellOutcomePresentation.EmitAsync(_events, caster, resolved);

    private AreaTargetResult BuildAreaResult(ICharacter caster, SpellCastAction spell, SpellCostVariant? variant, PF2eVec origin,
        PF2e.Vector2? point = null)
    {
        var area = AreaFor(caster, spell, variant) ?? spell.Area;
        AreaAim? aim = null;
        var tiles = area == null ? new List<PF2eVec>() : AreaTiles(caster, area, origin, point, out aim);
        var result = new AreaTargetResult { Origin = origin, AffectedTiles = tiles, AreaType = area?.Type ?? AreaType.None, Aim = aim };
        var seen = new HashSet<ICharacter>();
        foreach (var occ in tiles.SelectMany(tile => _grid.OccupantsAt(tile)))
            if (occ.Health?.IsDead == false && seen.Add(occ))
                result.AffectedCharacters.Add(occ);
        GrantedActions.AddRiders(result, null);
        if (spell is Ungilded.Rules.IEnemiesOnlyArea) Ungilded.Rules.ShatterMind.Spare(caster, result.AffectedCharacters);
        return result;
    }

    // ---------------------------------------------------------------- Spell helpers

    private static SpellCostVariant? ResolveVariant(ICharacter caster, SpellCastAction? spell, int variantIndex)
    {
        var variants = SpellVariantRules.Available(spell, caster);
        if (spell?.Spell?.CostVariants == null || variantIndex < 0
            || variantIndex >= variants.Count)
            return null;
        return variants[variantIndex];
    }

    /// <summary>How a spell (variant) selects what it affects. Shared with SpellEntryFactory.</summary>
    internal static TargetingKind KindOf(SpellCastAction spell, SpellCostVariant? variant)
    {
        if (SpellCastChoices.IsStaged(spell)) return TargetingKind.SelfArea;
        bool area = spell.RequiresAreaTarget || (variant?.IsAreaEffect ?? false);
        bool selfCentered = variant?.IsSelfCentered ?? false;
        // A self-centred cone or line still points one way, so the player aims it like any cone.
        bool directional = variant?.Area?.Type is AreaType.Cone or AreaType.Line;
        if (area && selfCentered && !directional) return TargetingKind.SelfArea;
        if (area && ContiguousSquares.AreaOf(spell, variant) != null) return TargetingKind.SquaresAim;
        if (area) return TargetingKind.AreaAim;

        TargetMode mode = variant?.TargetMode ?? spell.TargetMode;
        int max = variant?.MaxTargets > 0 ? variant.MaxTargets : spell.MaxTargets;
        if (mode == TargetMode.Any) return max <= 1 ? TargetingKind.SingleAny : TargetingKind.MultiAny;
        if (mode == TargetMode.Allies) return max > 1 ? TargetingKind.MultiAlly : TargetingKind.SingleAlly;
        return max > 1 ? TargetingKind.MultiEnemy : TargetingKind.SingleEnemy;
    }

    private static int PlannedMaxTargets(ICharacter caster, SpellCastAction spell, SpellCostVariant? variant)
        => PF2e.Spellcasting.Heightening.SpellHeightening.MaxTargetsAt(spell.Spell,
            variant?.MaxTargets > 0 ? variant.MaxTargets : spell.EffectiveMaxTargets, spell.GetPlannedCastRank(caster));

    private static TargetingKind ExecutionKind(ICharacter caster, SpellCastAction spell, SpellCostVariant? variant)
    {
        var kind = KindOf(spell, variant);
        if (PlannedMaxTargets(caster, spell, variant) <= 1) return kind;
        return kind switch { TargetingKind.SingleEnemy => TargetingKind.MultiEnemy, TargetingKind.SingleAlly => TargetingKind.MultiAlly,
            TargetingKind.SingleAny => TargetingKind.MultiAny, _ => kind };
    }

    private static bool IsMulti(TargetingKind kind)
        => kind is TargetingKind.MultiEnemy or TargetingKind.MultiAlly or TargetingKind.MultiAny;

    /// <summary>Living creatures on either side within the spell's range, the caster included.</summary>
    private static IEnumerable<ICharacter> AnyInRange(ICharacter caster, SpellCastAction spell, SpellCostVariant? variant)
    {
        int range = RangeTiles(caster, spell, variant);
        var registry = CombatantQuery.RegistryOf(caster);
        return CombatantQuery.TargetsInRange(registry, caster, range, enemies: true)
            .Concat(CombatantQuery.TargetsInRange(registry, caster, range, enemies: false)).Distinct();
    }

    /// <summary>Creatures of one side within the spell's range that it has line of effect to.</summary>
    /// <summary>The spell as it would be cast with <paramref name="variant"/>, to judge one target.</summary>
    private static SpellCastAction Judge(SpellCastAction spell, SpellCostVariant? variant)
        => spell.SupportsIsolatedExecution ? spell.CreateExecution(variant) : spell;

    private static IEnumerable<ICharacter> Reachable(ICharacter caster, SpellCastAction spell, SpellCostVariant? variant, bool enemies)
        => CombatantQuery.TargetsInRange(CombatantQuery.RegistryOf(caster), caster, RangeTiles(caster, spell, variant), enemies)
            .Where(t => SpellLineOfEffect.Reaches(caster, spell, t));

    private static int RangeTiles(ICharacter caster, SpellCastAction spell, SpellCostVariant? variant)
    {
        if (GhostlyCarrierBehavior.CanDeliver(caster, spell, caster, variant)) return GhostlyCarrierBehavior.ReachFeet / MovementActions.FeetPerTile;
        int feet = ReachSpellRules.GetRangeFeet(caster, spell, variant);
        int tiles = feet / MovementActions.FeetPerTile;
        return tiles <= 0 ? 1 : tiles; // 0 ft = touch/adjacent
    }
}
