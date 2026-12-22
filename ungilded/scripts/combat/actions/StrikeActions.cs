using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.Grid;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// The weapon half of the player action surface: Strike and Raise a Shield, plus the previews the
/// UI shows before the player commits (targets in reach, hit chance, current MAP, shield gating).
/// Every Strike runs through an engine <see cref="StrikeAction"/>, so its CanPerform gates (condition
/// restrictions, line of effect, reach) decide the targets, and the strike is claimed on the
/// encounter's event channel so the host presents it once.
/// </summary>
internal sealed class StrikeActions
{
    private readonly BattleEventEmitter _events;
    private readonly EncounterRuntime? _runtime;
    private readonly BattleRunner _runner;
    private readonly RaiseShieldAction _raiseShield = new();

    /// <param name="runtime">The encounter; null reads the runner's services.</param>
    internal StrikeActions(BattleEventEmitter events, EncounterRuntime? runtime, BattleRunner runner)
    {
        _events = events;
        _runtime = runtime;
        _runner = runner;
    }

    private EncounterEvents Channel => _runtime?.Events ?? _runner.Events;

    private IEnumerable<ICharacter> Enemies(ICharacter character, System.Func<ICharacter, bool> inRange)
        => CombatantQuery.ScanCombatants(_runtime != null ? _runtime.World.Registry : CombatantQuery.RegistryOf(character),
            character, enemies: true, inRange);

    /// <summary>A Strike with the equipped weapon, as the bar offers it.</summary>
    internal static StrikeAction WeaponStrike() => new()
    {
        ActionName = "Strike", ActionCostCount = 1, RequiresTarget = true,
        TargetMode = TargetMode.Enemies,
    };

    // ---------------------------------------------------------------- Queries

    /// <summary>A Strike with <paramref name="weapon"/>, or with the equipped weapon when null.</summary>
    internal static StrikeAction WeaponStrike(WeaponInstance? weapon)
    {
        var strike = WeaponStrike();
        strike.WeaponOverride = weapon;
        return strike;
    }

    internal const string WeaponIdPrefix = "strike-with:";

    internal static bool IsWeaponStrikeId(string id) => id.StartsWith(WeaponIdPrefix, StringComparison.Ordinal);

    /// <summary>Held weapons other than the equipped one that can Strike (Player Core: a held item usable as
    /// a weapon, such as a torch as an improvised weapon). The menu's Strike row uses the equipped weapon.</summary>
    internal static IReadOnlyList<WeaponInstance> OtherHeldWeapons(ICharacter character)
    {
        var equipped = WeaponAttackCalculator.ResolveWeapon(character);
        return HeldWeaponRules.Find(character, weapon => weapon.IsLoaded && !ReferenceEquals(weapon, equipped)
            && StrikeWeaponChoiceRules.GetWeapons(character).Contains(weapon));
    }

    /// <summary>The held weapon an entry id names, while the character still holds it.</summary>
    internal static WeaponInstance? ResolveWeapon(ICharacter character, string id)
    {
        if (!IsWeaponStrikeId(id) || !int.TryParse(id[WeaponIdPrefix.Length..], out int index)) return null;
        var weapons = OtherHeldWeapons(character);
        return index >= 0 && index < weapons.Count ? weapons[index] : null;
    }

    /// <summary>One Attack entry per other held weapon: "Strike (Torch)".</summary>
    internal List<SkillEntryView> GetWeaponEntries(ICharacter character)
    {
        var list = new List<SkillEntryView>();
        int actions = character.Actions?.TotalActionsRemaining ?? 0;
        var weapons = OtherHeldWeapons(character);
        for (int i = 0; i < weapons.Count; i++)
        {
            bool hasTargets = GetStrikeTargets(character, weapons[i]).Count > 0;
            bool castable = actions > 0 && hasTargets;
            list.Add(new SkillEntryView
            {
                ActionId = WeaponIdPrefix + i,
                IsCharacterAbility = true,
                Group = ActionMenuGroup.Abilities,
                Name = $"Strike ({weapons[i].ItemName})",
                ActionCost = 1,
                CostText = "1a",
                Targeting = TargetingKind.SingleEnemy,
                Castable = castable,
                Description = $"{weapons[i].GetEffectiveDamageDice()} {weapons[i].DamageType.ToString().ToLowerInvariant()}.",
                UnavailableReason = castable ? "" : actions <= 0 ? CombatantQuery.NeedsActionsReason(1, actions) : "No targets in reach",
            });
        }
        return list;
    }

    /// <summary>Living enemies the character may Strike now: within weapon reach and allowed by the
    /// engine Strike's CanPerform and the class lockouts.</summary>
    /// <param name="weapon">The held weapon to Strike with; null for the equipped one.</param>
    internal List<ICharacter> GetStrikeTargets(ICharacter character, WeaponInstance? weapon = null)
    {
        var strike = WeaponStrike(weapon);
        if (Ungilded.Rules.ClassAction.Restriction(character, strike) != null) return new();
        int reach = WeaponRangeRules.RangeTiles(character, WeaponAttackCalculator.ResolveWeapon(character, weapon));
        return new List<ICharacter>(Enemies(character, other =>
            FlankingCalculator.IsWithinReach(
                character.GridPosition, character.TileWidth,
                other.GridPosition, other.TileWidth, reach)
            && strike.CanPerform(character, other)));
    }

    internal AttackPreviewData? GetAttackPreview(ICharacter attacker, ICharacter target, WeaponInstance? weapon = null)
    {
        if (attacker == null || target == null) return null;
        return CombatPreviewCalculator.CalculateAttackPreview(attacker, target, weapon);
    }

    /// <summary>Current MAP the character would suffer on their next Strike (0 / -4/-5 / -8/-10).</summary>
    internal int GetCurrentMap(ICharacter character)
    {
        var weapon = WeaponAttackCalculator.ResolveWeapon(character);
        return character.Combat?.GetCurrentMAP(weapon.IsAgile) ?? 0;
    }

    /// <summary>Why Raise a Shield is disabled right now (engine-sourced: no shield / already raised /
    /// destroyed / not in hand), or null when it can be performed. Reuses the shared action instance
    /// so the UI never has to re-derive shield rules itself.</summary>
    internal string? GetRaiseShieldDisabledReason(ICharacter character)
        => _raiseShield.CanPerform(character) ? null : _raiseShield.GetValidationErrorMessage(character);

    /// <summary>True when the creature's first melee stat-block strike reaches the target now. The
    /// scripted turns check it before they force a roll for the Strike.</summary>
    internal static bool CanCreatureStrike(ICharacter character, ICharacter target)
    {
        if (target?.Health == null || target.Health.IsDead) return false;
        if (CreatureStrikeIndex(character) is not { } index || character.CreatureStats!.GetStrike(index) is not { } strike)
            return InWeaponReach(character, target);
        int reach = strike.IsRanged ? strike.RangeFeet / MovementActions.FeetPerTile : strike.MeleeReachTiles;
        return FlankingCalculator.IsWithinReach(character.GridPosition, character.TileWidth,
            target.GridPosition, target.TileWidth, reach);
    }

    private static bool InWeaponReach(ICharacter character, ICharacter target, WeaponInstance? weapon = null)
        => FlankingCalculator.IsWithinReach(character.GridPosition, character.TileWidth,
            target.GridPosition, target.TileWidth, WeaponRangeRules.RangeTiles(character, WeaponAttackCalculator.ResolveWeapon(character, weapon)));

    // ---------------------------------------------------------------- Commands

    /// <summary>Strike a target (1 action). Mirrors AITurnExecutor's equipped-weapon branch.</summary>
    /// <param name="weapon">The held weapon to Strike with; null for the equipped one.</param>
    internal async Task<ActionExecutionResult> ExecuteStrike(ICharacter character, ICharacter target, WeaponInstance? weapon = null)
    {
        if (target?.Health == null || target.Health.IsDead) return ActionExecutionResult.Rejected;
        if (!InWeaponReach(character, target, weapon)) return ActionExecutionResult.Rejected;

        var strike = WeaponStrike(weapon);
        if (Ungilded.Rules.ClassAction.Restriction(character, strike) != null)
            return ActionExecutionResult.Rejected;
        StrikeContext? strikeCtx = null;
        ActionExecutionResult result;
        using (Channel.ClaimStrikes(character, strike))
            result = await strike.ExecuteWithResultAsync(character, target, ctx => strikeCtx = ctx);
        if (result == ActionExecutionResult.Completed && strikeCtx != null)
            await _events.EmitStrike(character, target, strikeCtx);
        return result;
    }

    /// <summary>The index of the creature's first melee stat-block strike (0 when it has only
    /// ranged ones), or null for a character that strikes with equipment.</summary>
    internal static int? CreatureStrikeIndex(ICharacter character)
    {
        var stats = character.CreatureStats;
        if (stats == null || stats.StrikeCount == 0) return null;
        for (int i = 0; i < stats.StrikeCount; i++)
            if (stats.GetStrike(i) is { IsRanged: false }) return i;
        return 0;
    }

    /// <summary>
    /// Strike with a creature's first melee stat-block strike (1 action), as AITurnExecutor's
    /// creature branch does, for scripted enemy turns. Falls back to <see cref="ExecuteStrike"/> for
    /// a character with no stat-block strikes.
    /// </summary>
    internal async Task<ActionExecutionResult> ExecuteCreatureStrike(ICharacter character, ICharacter target)
    {
        if (CreatureStrikeIndex(character) is not { } index || character.CreatureStats!.GetStrike(index) is null)
            return await ExecuteStrike(character, target);
        if (!CanCreatureStrike(character, target)) return ActionExecutionResult.Rejected;
        var strike = WeaponStrike();
        strike.CreatureStrikeIndex = index;
        StrikeContext? strikeCtx = null;
        ActionExecutionResult result;
        using (Channel.ClaimStrikes(character, strike))
            result = await strike.ExecuteWithResultAsync(character, target, ctx => strikeCtx = ctx);
        if (result == ActionExecutionResult.Completed && strikeCtx != null)
            await _events.EmitStrike(character, target, strikeCtx);
        return result;
    }

    /// <summary>Raise a Shield (1 action). Emits a ShieldRaised battle event on success.</summary>
    internal async Task<ActionExecutionResult> ExecuteRaiseShield(ICharacter character)
    {
        var result = _raiseShield.ExecuteWithResult(character);
        if (result != ActionExecutionResult.Completed)
            return result;

        await _events.Emit(new BattleEvent
        {
            Type = BattleEventType.ShieldRaised,
            Source = character,
            Description = $"{character.Name} raises a shield"
        });
        return ActionExecutionResult.Completed;
    }
}
