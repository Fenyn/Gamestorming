using System;
using System.Threading.Tasks;
using PF2e.Core;
using PF2e.Utilities;
using Ungilded.Content;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// The light guidance of Story mode's rat fights, Encounters 1 and 2. Each tip is a step tip beside
/// the part it names: it takes no input, restricts nothing, forces no die, and closes when the hero
/// spends an action or the turn ends. At most one opens at a turn start. Each shows once per run, so
/// a retry does not repeat it, and none shows for a hero on autobattle.
/// </summary>
internal sealed class FightTips
{
    internal const string ActionsId = "fight_actions";
    internal const string MapId = "fight_map";
    internal const string FlankingId = "fight_flanking";
    internal const string HpId = "fight_hp";

    internal const string HpTip = "HP carries over to the next fight. At 0 HP a hero is Dying.";

    private const int ActionsFight = 1;
    private const int FlankingFight = 2;

    private readonly EncounterStage _s;
    private readonly Func<string, bool> _claim;

    private FightTips(EncounterStage stage, Func<string, bool> claim)
    {
        _s = stage;
        _claim = claim;
    }

    /// <summary>Register the tips on the stage's hooks. Other fights get none.</summary>
    /// <param name="claim">True the first time a tip id is asked for in a run.</param>
    public static void Arm(EncounterStage stage, Func<string, bool> claim)
    {
        if (stage.Index is not (ActionsFight or FlankingFight)) return;
        var tips = new FightTips(stage, claim);
        stage.Hooks.OnTurnStarted(unit => { tips.Run(() => tips.TurnTip(unit)); return Task.CompletedTask; });
        stage.Hooks.AfterStrikeResolved(strike => { tips.Run(() => tips.StrikeTip(strike)); return Task.CompletedTask; });
    }

    /// <summary>The MAP tip with the penalties of the weapon the hero strikes with.</summary>
    internal static string MapTip(ICharacter hero)
    {
        int first = hero.Combat.GetCurrentMAP(agileWeapon: WeaponAttackCalculator.ResolveWeapon(hero).IsAgile);
        return $"Each extra attack made in a turn takes the multiple attack penalty (MAP): {first}, then {first * 2}.";
    }

    /// <summary>Play a tip beside the fight: combat does not wait for it.</summary>
    private async void Run(Func<Task> tip)
    {
        try { await tip(); }
        catch (OperationCanceledException) { }
        catch (Exception e) { Godot.GD.PushError($"[FightTips] {e}"); }
    }

    private async Task TurnTip(ICharacter unit)
    {
        if (!IsHero(unit) || !await MenuReady(unit)) return;
        if (_s.Index == ActionsFight && _claim(ActionsId))
            await _s.StepUntilSpent(unit, ActionsId, TutorialFocus.ActionPips(unit).Undimmed(), Encounter1Script.ActionsTip, "3 actions");
        else if (_s.Index == FlankingFight && _claim(FlankingId))
            await _s.StepUntilSpent(unit, FlankingId, TutorialFocus.Units(System.Linq.Enumerable.ToArray(_s.Enemies)).Undimmed(),
                Encounter3Script.FlankingTip, "flank", "off-guard");
        else if (unit.Health.CurrentHP < unit.Health.MaxHP && _claim(HpId))
            await _s.StepUntilSpent(unit, HpId, TutorialFocus.HpBar(unit).Undimmed(), HpTip, "HP", "Dying");
    }

    /// <summary>After a hero's first attack of a turn, once its menu is back with an action left.</summary>
    private async Task StrikeTip(StrikeInfo strike)
    {
        var hero = strike.Attacker;
        if (strike.IsReaction || !IsHero(hero) || !await MenuReady(hero)) return;
        if (hero.Combat.AttacksMadeThisTurn != 1 || (hero.Actions?.TotalActionsRemaining ?? 0) == 0 || !_claim(MapId)) return;
        await _s.StepUntilSpent(hero, MapId, TutorialFocus.Command("Strike").Undimmed(), MapTip(hero), "multiple attack penalty (MAP)");
    }

    private bool IsHero(ICharacter unit) => ReferenceEquals(unit, _s.Player) || ReferenceEquals(unit, _s.Friend);

    /// <summary>Wait for the hero's menu; false for a hero the AI plays or one whose turn passed.</summary>
    private Task<bool> MenuReady(ICharacter hero)
        => _s.WaitUntil(hero, () => _s.Session.PlayerTurnActive && !_s.Session.IsAutobattling(hero)
            && !_s.Dialogue.IsShowing && _s.Scene.Controller is { Busy: false });
}
