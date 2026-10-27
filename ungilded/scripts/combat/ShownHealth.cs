using PF2e.CharacterComponents;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// The board's HP bars follow the presenter, not the engine. A presented hit or heal moves the bars
/// on its HP pool to the HP its typed outcome recorded; HP that changes with no event of its own
/// shows at the next turn boundary; temporary HP granted by an action shows after it.
/// </summary>
public static class ShownHealth
{
    /// <summary>Move the bars after <paramref name="evt"/> has played.</summary>
    public static void AfterPresented(UnitTokens tokens, BattleEvent evt)
    {
        if (evt.Type is BattleEventType.TurnStarted or BattleEventType.TurnEnded) Sync(tokens);
        else if (evt.Type is BattleEventType.ActionUsed or BattleEventType.SpellCast) SyncTempHp(tokens);
        else if (evt.Type is BattleEventType.DamageDealt or BattleEventType.Healed && evt.Target?.Health is { } hit)
        {
            if (!SyncOutcomes(tokens, evt)) Sync(tokens, hit, GodotPresenter3D.HpAfter(evt));
        }
    }

    /// <summary>Sync each HP pool the event's damage and healing outcomes name, in engine order.
    /// False when the event carries no HP outcome.</summary>
    private static bool SyncOutcomes(UnitTokens tokens, BattleEvent evt)
    {
        bool any = false;
        foreach (var outcome in evt.Outcomes)
        {
            switch (outcome)
            {
                case DamageOutcome { Pool: { } pool } damage:
                    Sync(tokens, pool, Shown(pool, damage.HpBefore, damage.HpAfter));
                    any = true;
                    break;
                case HealingOutcome { Pool: { } pool } healing:
                    Sync(tokens, pool, Shown(pool, healing.HpBefore, healing.HpAfter));
                    any = true;
                    break;
            }
        }
        return any;
    }

    /// <summary>A loss recorded at 0 HP on a pool that is up again shows the live HP.</summary>
    private static int? Shown(Health pool, int before, int after)
        => before <= 0 && after <= 0 && pool.CurrentHP > 0 ? null : after;

    /// <summary>Sync the bars to the engine's HP.</summary>
    /// <param name="only">Sync only the bars on this pool: an eidolon shares its summoner's HP, so a
    /// hit on one moves both bars.</param>
    /// <param name="hp">The HP right after the hit just presented; null syncs to the live HP.</param>
    public static void Sync(UnitTokens tokens, Health? only = null, int? hp = null)
    {
        foreach (var unit in tokens.Values)
            if (unit.Character.Health is { } health && (only == null || ReferenceEquals(health, only))
                && ((hp ?? health.CurrentHP) != unit.ShownHp || health.TempHP != unit.ShownTempHp))
                unit.UpdateHealthBar(hp: hp);
    }

    /// <summary>Temporary HP granted by an action, with the bar's HP left where it is.</summary>
    public static void SyncTempHp(UnitTokens tokens)
    {
        foreach (var unit in tokens.Values)
            if (unit.Character.Health is { } health && health.TempHP != unit.ShownTempHp)
                unit.UpdateHealthBar(hp: unit.ShownHp);
    }
}
