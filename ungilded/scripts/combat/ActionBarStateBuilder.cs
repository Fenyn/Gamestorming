using System;
using System.Linq;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// Assembles the action bar's per-turn <see cref="ActionBarState"/> snapshot from the rules layer. Plain C#,
/// split from <see cref="PlayerTurnController"/> so the controller keeps to intents and modes. The hover
/// forecast comes from <see cref="ForecastBuilder"/>.
/// </summary>
internal static class ActionBarStateBuilder
{
    /// <param name="delayBlockedReason">Why Delay is closed (the controller's acted-this-turn rule
    /// or the session's turn-order reason), null when it is open.</param>
    internal static ActionBarState Build(PlayerActionExecutor exec, ICharacter current, TurnActionsView? turn = null, string? delayBlockedReason = null)
    {
        int actions = current.Actions?.TotalActionsRemaining ?? 0;

        // A compulsion's reason replaces the button's own: it names the spell and what it allows.
        string? strikeCompelled = exec.StrikeCompulsion(current);
        string? moveCompelled = exec.MoveCompulsion(current);
        string? shieldCompelled = exec.ShieldCompulsion(current);
        bool canStrike = !Ungilded.Rules.WayfarerFeature.State(current).FinisherUsed && actions > 0 && exec.GetStrikeTargets(current).Count > 0;
        bool canRaiseShield = actions > 0 && current.Equipment?.CanRaiseShield() == true && shieldCompelled == null;
        bool canDelay = actions > 0 && delayBlockedReason == null;
        bool canMove = actions > 0 && moveCompelled == null && exec.GetMovePlan(current).Options.Count > 0;

        var inspect = exec.Query(() => UnitInspectFactory.BuildInspectView(current, exec.Knowledge));

        return new ActionBarState
        {
            ActorName = current.Name,
            ActorId = current.CreatureStats == null ? current.Id : "",
            Resources = Ungilded.Rules.ClassStatus.Resources(current),
            ResourcePips = Ungilded.Rules.ClassStatus.ResourcePips(current)
                .Select(r => new ResourcePipView(r.Name, r.Current, r.Max)).ToArray(),
            ActionsRemaining = actions,
            Turn = turn ?? new(),
            CanStrike = canStrike,
            CanRaiseShield = canRaiseShield,
            HasShield = current.Equipment?.EquippedShield != null,
            CanDelay = canDelay,
            ClassName = inspect?.ClassName ?? "",
            Hp = inspect?.Hp ?? 0,
            MaxHp = inspect?.MaxHp ?? 0,
            Ac = inspect?.Ac ?? 0,
            StrikeDisabledReason = DisabledReason(canStrike, actions, strikeCompelled ?? Unloaded(current) ?? "No targets in reach"),
            ShieldDisabledReason = canRaiseShield ? null : shieldCompelled ?? exec.GetRaiseShieldDisabledReason(current),
            DelayDisabledReason = DisabledReason(canDelay, actions, delayBlockedReason ?? ""),
            MoveRestriction = actions > 0 ? moveCompelled ?? exec.MoveRestriction(current) : null,
            CanMove = canMove,
            MoveDisabledReason = DisabledReason(canMove, actions, moveCompelled ?? exec.MoveRestriction(current) ?? "No reachable tiles"),
            Map = exec.GetCurrentMap(current),
            SpellEntries = current.Spellcasting != null
                ? exec.GetSpellEntries(current)
                : Array.Empty<SpellEntryView>(),
            SkillEntries = exec.GetSkillEntries(current),
        };
    }

    /// <summary>"Crossbow is not loaded" while the weapon in the main hand has no shot.</summary>
    private static string? Unloaded(ICharacter actor)
        => PF2e.Utilities.WeaponAttackCalculator.ResolveWeapon(actor) is { IsLoaded: false } weapon ? $"{weapon.ItemName} is not loaded" : null;

    /// <summary>Common "no actions left" reason wins over the button-specific one; null when enabled.</summary>
    private static string? DisabledReason(bool can, int actionsRemaining, string specificReason)
        => can ? null : actionsRemaining <= 0 ? "No actions remaining" : specificReason;
}
