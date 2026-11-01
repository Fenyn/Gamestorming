using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.Exploration;
using PF2e.Spellcasting.Reactions;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Casts one catalog spell in a fresh encounter and judges the result.</summary>
public partial class SpellCoverageSpike
{
    private const int CasterLevel = 5;
    private static readonly TimeSpan CastTimeout = TimeSpan.FromSeconds(10);
    private static readonly PF2eVec CasterTile = new(5, 5), AllyTile = new(5, 4), EnemyTile = new(6, 5);

    private enum Verdict { Pass, Fail, Skip }

    private sealed record CastResult(string Id, string Lane, Verdict Verdict, string Detail, string Path);

    /// <summary>A Flick build whose bloodline gives the spell's tradition, or the bloodline that owns a focus spell.</summary>
    private static PF2eCharacter BuildCaster(SpellCastAction spell)
    {
        if (ClericCaster(spell) is { } cleric) return cleric;
        if (WizardCaster(spell) is { } wizard) return wizard;
        string bloodline = "elemental";
        var remaster = SorcererBloodlineCatalog.Ids.Where(id => SorcererBloodlineCatalog.Get(id).Remaster).OrderBy(id => id).ToList();
        if (spell.Spell.IsFocusSpell)
            bloodline = remaster.FirstOrDefault(id => SorcererBloodlineCatalog.Get(id).IsBloodlineFocusSpell(spell.SpellId)) ?? bloodline;
        else if (spell.Spell.Traditions?.Count > 0)
            bloodline = remaster.FirstOrDefault(id =>
            {
                var definition = SorcererBloodlineCatalog.Get(id);
                var choice = definition.FindChoice(FreeplayBloodlines.Choice(id, null));
                return spell.Spell.Traditions.Contains(definition.GetTradition(choice));
            }) ?? bloodline;
        var hero = PresetCharacters.BuildFreeplay(new FreeplayBuild
        {
            HeroId = "flick", Bloodline = bloodline, BloodlineChoice = FreeplayBloodlines.Choice(bloodline, null),
            OffHand = ShieldCasters.Contains(spell.SpellId) ? "shield" : null,
        }, CasterLevel);
        hero.TeamId = 1;
        return hero;
    }

    private static PF2eCharacter? BuildEnemy(DataManager data, string spellId)
    {
        var reference = UndeadTargets.Contains(spellId) ? EncounterTables.SkeletonGuard
            : GoblinImmune.Contains(spellId) ? EncounterTables.KoboldWarrior
            : AnimalTargets.Contains(spellId) ? EncounterTables.Wolf : EncounterTables.GoblinWarrior;
        var definition = data.ResolveCreature(reference);
        if (definition == null) return null;
        var enemy = CreatureFactory.Create(definition, teamId: 2);
        enemy.Health.OverrideMaxHP(200);
        enemy.Health.SetCurrentHP(150);
        return enemy;
    }

    /// <summary>Spells whose only creature target is undead.</summary>
    private static readonly HashSet<string> UndeadTargets = new() { "vitality-lash", "bind-undead" };

    /// <summary>Goblins are immune to goblin pox.</summary>
    private static readonly HashSet<string> GoblinImmune = new() { "goblin-pox" };

    /// <summary>Spells whose only creature target is an animal.</summary>
    private static readonly HashSet<string> AnimalTargets = new() { "animal-vision" };

    private async Task<CastResult> CastOne(DataManager data, string id)
    {
        string lane = LaneOf(id);
        var definition = SpellCatalog.Create(id);
        if (definition.Spell == null) return new(id, lane, Verdict.Fail, "catalog entry has no SpellDefinition", "-");
        var caster = BuildCaster(definition);
        var ally = PrologueCast.BuildPlayer(teamId: 1);
        var enemy = BuildEnemy(data, id);
        if (enemy == null) return new(id, lane, Verdict.Fail, "test enemy did not resolve", "-");
        // Creatures carry no items; item spells (Charitable Urge, Magnetic Attraction) need a held weapon.
        if (PF2e.Import.GameDataLoader.FindEquipment("dagger")?.ToWeaponDefinition() is { } dagger) enemy.Equipment?.DrawMainHand(dagger);
        caster.Spellcasting.Cantrips.Clear();
        caster.Spellcasting.LeveledSpells.Clear();
        caster.Spellcasting.ClearSignatureSpells();
        definition.CastingSource = caster.Spellcasting.Sources[0];
        if (definition.Spell.IsCantrip) caster.Spellcasting.Cantrips.Add(definition);
        else caster.Spellcasting.LeveledSpells.Add(definition);
        caster.Health.SetCurrentHP(Math.Max(1, caster.Health.MaxHP / 2));
        ally.Health.SetCurrentHP(Math.Max(1, ally.Health.MaxHP / 2));

        var grid = BattleGrid.CreateFlat(12, 12);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        using var choices = new PlayerChoices(scope.Runtime.Choices);
        var units = new List<ICharacter> { caster, ally, enemy };
        grid.PlaceCreature(caster, CasterTile);
        grid.PlaceCreature(ally, AllyTile);
        grid.PlaceCreature(enemy, EnemyTile);
        foreach (var unit in units) scope.Registry.Register(unit);
        scope.Turns.StartEncounterWithFixedOrder(units.ToList());
        caster.Actions.RefillActions();

        var runner = new BattleRunner(scope.Runtime);
        runner.SetPresenter(_ => Task.CompletedTask);
        var executor = new PlayerActionExecutor(runner, grid, spellId => SpellCatalog.TryCreate(spellId, out var s) ? s : null)
        {
            ForcedMovementDestinationChooser = (_, _, tiles) => Task.FromResult<PF2eVec?>(tiles.Count > 0 ? tiles[tiles.Count / 2] : null),
        };
        var arena = new Arena { Caster = caster, Ally = ally, Enemy = enemy, Grid = grid, Scope = scope, Executor = executor, Definition = definition };

        string path = "host";
        string? note = null;
        try
        {
            if (Setups.TryGetValue(id, out var setup))
            {
                var prepared = await WithTimeout(SetupAsync(setup, arena));
                if (prepared == null) return new(id, lane, Verdict.Fail, "setup timed out", "setup");
            }
            caster.Actions.RefillActions();
            caster.Spellcasting.RefillFocusPoints();
            var blocked = (definition as ExplorationSpellCastAction)?.BlockedReason(caster, arena.Target);
            if (blocked != null) scope.Turns.EndEncounter();

            int slots = SlotTotal(caster), focus = caster.Spellcasting.CurrentFocusPoints;
            using var observer = new Observer(caster, units.Concat(arena.Target is { } t && !units.Contains(t) ? new[] { t } : Array.Empty<ICharacter>()).ToList(), scope.Registry);
            int variant = PickVariant(definition);
            ActionExecutionResult result;
            if (definition is ReactionSpellCastAction reaction)
            {
                path = "reaction";
                Enqueue(arena);
                var reacted = await WithTimeout(CastReaction(arena, reaction));
                if (reacted == null) return new(id, lane, Verdict.Fail, "reaction cast timed out", path);
                (result, note) = reacted.Value;
            }
            else if (blocked != null)
            {
                path = "exploration";
                var explored = (await WithTimeout(ExploreAsync(arena)))?.Value;
                if (explored == null) return new(id, lane, Verdict.Fail, "exploration cast timed out", path);
                result = explored.Outcome;
                note = explored.Reason;
                if (explored.Outcome == ActionExecutionResult.Completed)
                    note = Evidence(explored) ?? NoRecord;
            }
            else
            {
                result = ActionExecutionResult.Rejected;
                if (arena.CoreTargets != null)
                {
                    Enqueue(arena);
                    var picked = await WithTimeout(executor.ExecuteCastTargets(caster, definition.SpellId, variant, arena.CoreTargets, arena.SlotRank));
                    if (picked == null) return new(id, lane, Verdict.Fail, "host cast timed out", path);
                    result = picked.Value;
                }
                else
                {
                    Enqueue(arena);
                    var squares = Squares(arena, variant);
                    var hosted = await WithTimeout(squares != null
                        ? executor.ExecuteCastSquares(caster, definition.SpellId, variant, squares, arena.SlotRank)
                        : executor.ExecuteCast(caster, definition.SpellId, variant, Aim(arena, variant), arena.SlotRank));
                    if (hosted == null) return new(id, lane, Verdict.Fail, "host cast timed out", path);
                    result = hosted.Value;
                }
                if (result == ActionExecutionResult.Rejected)
                {
                    path = "core";
                    Enqueue(arena);
                    var core = await WithTimeout(CoreCast(arena, variant));
                    if (core == null) return new(id, lane, Verdict.Fail, "Core cast timed out", path);
                    result = core.Value;
                    if (result == ActionExecutionResult.Rejected)
                        note = definition.GetValidationErrorMessage(caster, CoreTarget(arena, variant)) ?? "rejected by host and Core";
                }
            }
            if (result != ActionExecutionResult.Completed)
                return new(id, lane, Verdict.Fail, $"{result}: {note ?? "no reason"}", path);

            if (arena.CostBaseline is { } baseline) (slots, focus) = baseline;
            var spent = Spent(definition, caster, slots, focus, arena.ExpectedAdditionalSlotCost);
            if (spent != null) return new(id, lane, Verdict.Fail, spent, path);
            var changes = observer.Changes();
            if (arena.Probe?.Invoke() is { } probed) changes.Insert(0, probed);
            if (path is "reaction" or "exploration" && note != null && note != NoRecord) changes.Insert(0, note);
            if (changes.Count == 0) return new(id, lane, Verdict.Fail, note ?? "no observable outcome", path);
            return new(id, lane, Verdict.Pass, string.Join("; ", changes.Take(3)), path);
        }
        catch (Exception e)
        {
            return new(id, lane, Verdict.Fail, $"{e.GetType().Name}: {e.Message}".Replace('\n', ' '), path);
        }
        finally
        {
            scope.Runtime.Random.ClearAllOverrides();
        }
    }

    private static async Task<string> SetupAsync(Func<Arena, Task> setup, Arena arena)
    {
        await setup(arena);
        return "ready";
    }

    /// <summary>The task's result, or null when it runs past <see cref="CastTimeout"/>.</summary>
    private static async Task<Box<T>?> WithTimeout<T>(Task<T> task)
    {
        var done = await Task.WhenAny(task, Task.Delay(CastTimeout));
        return done == task ? new Box<T>(await task) : null;
    }

    private sealed record Box<T>(T Value);

    private static int SlotTotal(ICharacter caster) => Enumerable.Range(1, 10).Sum(rank => caster.Spellcasting.GetCurrentSlots(rank));

    /// <summary>Check the ordinary casting cost and any additional printed slot cost exactly.</summary>
    private static string? Spent(SpellCastAction spell, ICharacter caster, int slots, int focus, int additionalSlotCost)
    {
        int slotsSpent = slots - SlotTotal(caster), focusSpent = focus - caster.Spellcasting.CurrentFocusPoints;
        int expectedSlots = (spell.Spell.IsCantrip || spell.Spell.IsFocusSpell ? 0 : 1) + additionalSlotCost;
        int expectedFocus = spell.Spell.IsFocusSpell ? 1 : 0;
        return slotsSpent == expectedSlots && focusSpent == expectedFocus ? null
            : $"spent {slotsSpent} slots, {focusSpent} focus; expected {expectedSlots} slots, {expectedFocus} focus";
    }

    /// <summary>The variant with the most actions that fits in one turn, or -1 without variants.</summary>
    private static int PickVariant(SpellCastAction spell)
    {
        var variants = spell.Spell.CostVariants;
        if (variants == null || variants.Count == 0) return -1;
        int best = -1;
        for (int i = 0; i < variants.Count; i++)
        {
            if (variants[i].SpansTwoRounds || variants[i].ActionCost > 3) continue;
            if (best < 0 || variants[i].ActionCost > variants[best].ActionCost) best = i;
        }
        return best < 0 ? 0 : best;
    }

    private static bool Helps(SpellCastAction spell)
        => (spell.Spell.AiHint & (SpellAiHint.Buff | SpellAiHint.Heal)) != 0
           && (spell.Spell.AiHint & (SpellAiHint.Damage | SpellAiHint.Debuff)) == 0;

    private static SpellCostVariant? VariantAt(SpellCastAction spell, int variant)
        => variant >= 0 ? spell.Spell.CostVariants[variant] : null;

    private static bool SelfRange(SpellCastAction spell, int variant)
        => (VariantAt(spell, variant)?.RangeKind ?? spell.RangeKind) == SpellRangeKind.Self
           && VariantAt(spell, variant)?.IsAreaEffect != true && !spell.RequiresAreaTarget;

    /// <summary>The creature a cast aims at: the setup's pick, the caster for a self spell, else the ally or the enemy.</summary>
    private static ICharacter CoreTarget(Arena a, int variant)
    {
        if (a.Target != null) return a.Target;
        if (SelfRange(a.Definition, variant)) return a.Caster;
        var mode = VariantAt(a.Definition, variant)?.TargetMode ?? a.Definition.TargetMode;
        return Helps(a.Definition) || mode == TargetMode.Allies ? a.Ally : a.Enemy;
    }

    /// <summary>Make the defense roll land: a natural 20 on spell attacks and counteract checks, a natural 1 on saves.</summary>
    private static void Enqueue(Arena a)
    {
        var dice = a.Scope.Runtime.Random;
        dice.ClearAllOverrides();
        if (a.Dice != null) dice.EnqueueDie(a.Dice);
        if (a.D20 is int forced) { dice.EnqueueD20(forced, forced, forced, forced); return; }
        switch (a.Definition.Spell.DefenseType)
        {
            case SpellDefenseType.SpellAttack: dice.EnqueueD20(20, 20, 20, 20); break;
            case SpellDefenseType.Save:
            case SpellDefenseType.BasicSave: dice.EnqueueD20(1, 1, 1, 1); break;
        }
    }

    private static PF2eVec? Aim(Arena a, int variant)
    {
        var (executor, caster, ally, enemy, spell) = (a.Executor, a.Caster, a.Ally, a.Enemy, a.Definition);
        var plan = executor.GetSpellTargets(caster, spell.SpellId, variant);
        bool helps = Helps(spell);
        if (plan.Kind != TargetingKind.SelfArea && plan.Kind != TargetingKind.AreaAim)
        {
            var target = CoreTarget(a, variant);
            if (a.Target != null || SelfRange(spell, variant) || plan.Tiles.Contains(target.GridPosition)) return target.GridPosition;
        }
        switch (plan.Kind)
        {
            case TargetingKind.SelfArea:
                return null;
            case TargetingKind.AreaAim:
                if (plan.Tiles.Count == 0) return enemy.GridPosition;
                return plan.Tiles.OrderByDescending(tile =>
                {
                    var covered = executor.GetAreaTemplateTiles(caster, spell.SpellId, tile, variant);
                    int enemies = covered.Contains(enemy.GridPosition) ? 1 : 0;
                    int friends = (covered.Contains(ally.GridPosition) ? 1 : 0) + (covered.Contains(caster.GridPosition) ? 1 : 0);
                    return helps ? friends * 2 - enemies : enemies * 2 - friends;
                }).ThenBy(tile => Math.Abs(tile.x - enemy.GridPosition.x) + Math.Abs(tile.y - enemy.GridPosition.y)).First();
            case TargetingKind.SingleAlly:
            case TargetingKind.MultiAlly:
                if (plan.Tiles.Contains(ally.GridPosition)) return ally.GridPosition;
                return plan.Tiles.Contains(caster.GridPosition) || plan.Tiles.Count == 0 ? caster.GridPosition : plan.Tiles.First();
            case TargetingKind.SingleAny:
                var preferred = helps ? ally : enemy;
                if (plan.Tiles.Contains(preferred.GridPosition)) return preferred.GridPosition;
                return plan.Tiles.Count > 0 ? plan.Tiles.First() : preferred.GridPosition;
            default:
                if (plan.Tiles.Contains(enemy.GridPosition)) return enemy.GridPosition;
                return plan.Tiles.Count > 0 ? plan.Tiles.First() : enemy.GridPosition;
        }
    }

    /// <summary>For a SquaresAim spell, the squares grown from the enemy's square (the ally's for a helpful spell)
    /// over the lit squares; null for every other kind.</summary>
    private static List<PF2eVec>? Squares(Arena a, int variant)
    {
        var plan = a.Executor.GetSpellTargets(a.Caster, a.Definition.SpellId, variant);
        if (plan.Kind != TargetingKind.SquaresAim || plan.Tiles.Count == 0) return null;
        var wanted = Helps(a.Definition) ? a.Ally : a.Enemy;
        var seed = plan.Tiles.Contains(wanted.GridPosition) ? wanted.GridPosition : plan.Tiles.First();
        var grown = ContiguousSquares.Grow(seed, plan.SquareCount, plan.Tiles.Contains,
            set => -set.Count(s => s.Equals(a.Caster.GridPosition) || s.Equals((Helps(a.Definition) ? a.Enemy : a.Ally).GridPosition)));
        return grown.Count == plan.SquareCount ? grown : null;
    }

    /// <summary>The Core path when the host refuses the cast: a fresh execution at the preferred creature.</summary>
    private static async Task<ActionExecutionResult> CoreCast(Arena a, int variant)
    {
        var (definition, caster) = (a.Definition, a.Caster);
        var chosen = VariantAt(definition, variant);
        var execution = definition.CreateExecution(chosen);
        if (a.SlotRank.HasValue) execution.RequestedSlotRank = a.SlotRank;
        if (a.CoreTargets != null) return await execution.ExecuteMultiTargetWithResultAsync(caster, a.CoreTargets.ToList());
        var target = CoreTarget(a, variant);
        if (execution.RequiresAreaTarget || chosen?.IsAreaEffect == true)
        {
            var area = new AreaTargetResult { Origin = target.GridPosition, AffectedTiles = new List<PF2eVec> { target.GridPosition } };
            area.AffectedCharacters.Add(target);
            return await execution.ExecuteAreaWithResultAsync(caster, area);
        }
        if (!execution.EffectiveRequiresTarget && !execution.CanPerform(caster, target)) target = null!;
        return await execution.ExecuteWithResultAsync(caster, target);
    }

    private const string NoRecord = "exploration cast stored no record";

    /// <summary>What an exploration cast produced (record, instant fact, detection, message), or null.</summary>
    private static string? Evidence(ExplorationCastResult result)
    {
        var parts = new List<string>();
        if (result.Record != null) parts.Add($"exploration record ({result.Record.Grants.Count} grants)");
        if (result.Instant.Count > 0) parts.Add("instant " + string.Join(",", result.Instant.Select(g => g.Kind)));
        if (result.Detection != null) parts.Add("detection");
        if (result.Messages.Count > 0) parts.Add($"{result.Messages.Count} messages");
        return parts.Count > 0 ? string.Join("; ", parts) : null;
    }

    /// <summary>Cast an exploration-only spell outside the encounter, trying no target, then the ally, then the enemy.</summary>
    private static async Task<ExplorationCastResult> ExploreAsync(Arena a)
    {
        var (caster, spell) = (a.Caster, a.Definition);
        var profile = ExplorationSpells.Profile(spell.SpellId);
        ExplorationCastResult? last = null;
        var candidates = a.Target != null ? new[] { a.Target } : new ICharacter?[] { null, a.Ally, a.Enemy };
        foreach (var creature in candidates)
        {
            var request = new ExplorationCastRequest { SlotRank = a.SlotRank };
            if (creature != null) request.Creatures.Add(creature);
            if (profile?.TargetsObjects == true) request.Objects.Add(ExplorationTarget.Object("spike-object", "Test object"));
            if (profile?.Options?.Length > 0) request.Option = profile.Options[0];
            a.CostBaseline = (SlotTotal(caster), caster.Spellcasting.CurrentFocusPoints);
            a.Scope.Runtime.Random.ClearAllOverrides();
            if (a.D20 is int forced) a.Scope.Runtime.Random.EnqueueD20(forced, forced, forced, forced);
            var result = await ExplorationSpells.CastAsync(caster, spell, request);
            if (result.Outcome == ActionExecutionResult.Completed && Evidence(result) != null) return result;
            if (last == null || last.Outcome != ActionExecutionResult.Completed) last = result;
        }
        return last!;
    }
}
