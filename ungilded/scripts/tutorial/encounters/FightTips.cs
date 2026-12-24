using System;
using System.Threading.Tasks;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// The light guidance of Story mode's rat fights, Encounters 1 and 2. Each tip is a step tip beside
/// the part it names: it restricts nothing, forces no die, and closes when the hero acts, the turn
/// ends or its box is clicked. At most one opens at a turn start. Each shows once per run, so
/// a retry does not repeat it, and none shows for a hero on autobattle.
/// </summary>
internal sealed class FightTips
{
    internal const string ActionsId = "fight_actions";
    internal const string MapId = "fight_map";
    internal const string FlankingId = "fight_flanking";
    internal const string HpId = "fight_hp";
    internal const string AimId = "fight_aim";
    internal const string FlaskId = "fight_flask";

    internal const string HpTip = "At 0 HP a hero is Dying. Both heroes return to full HP after a won fight.";

    internal const string AimTipText = "A Strike rolls a d20 and adds your attack bonus. A total that meets the target's AC hits. "
        + "Beating the AC by 10 is a critical hit: double damage.";

    /// <summary>The flask tip with the flask's splash from its definition.</summary>
    internal static string FlaskTip(BombDefinition flask)
        => $"The Friend can throw an Acid Flask from Items. Its {flask.SplashDamage} acid splash also hits everyone next to the target, allies included.";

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
        if (_s.Index == ActionsFight) Run(() => AimTip(unit));
        if (_s.Index == ActionsFight && _claim(ActionsId))
            await _s.StepUntilSpent(unit, ActionsId, TutorialFocus.ActionPips(unit).Undimmed(), Encounter1Script.ActionsTip, "3 actions");
        else if (ReferenceEquals(unit, _s.Friend) && unit.Equipment.Consumables.GetCount(AlchemicalItems.AcidFlaskLesserId) > 0 && _claim(FlaskId))
            await MenuTip(unit, FlaskId, "Items", FlaskTip(AlchemicalItems.AcidFlaskLesser()), "Acid Flask", "splash");
        else if (_s.Index == FlankingFight && _claim(FlankingId))
            await _s.StepUntilSpent(unit, FlankingId, TutorialFocus.Units(System.Linq.Enumerable.ToArray(_s.Enemies)).Undimmed(),
                Encounter3Script.FlankingTip, "flank", "off-guard");
        else if (unit.Health.CurrentHP < unit.Health.MaxHP && _claim(HpId))
            await _s.StepUntilSpent(unit, HpId, TutorialFocus.HpBar(unit).Undimmed(), HpTip, "HP", "Dying");
    }

    /// <summary>The first time a hero aims a Strike at the first fight's rat: how the roll works, beside
    /// the held attack preview, until the aim ends.</summary>
    private async Task AimTip(ICharacter unit)
    {
        var rat = _s.Enemy(PrologueMaps.RatAnchor);
        bool Aiming() => _s.Scene.Controller is { Busy: false, Mode: PlayerTurnMode.SelectingStrike };
        if (!await _s.WaitUntil(unit, Aiming) || !_claim(AimId)) return;
        using (_s.Step(AimId, (TutorialFocus.AttackPreview(rat) + TutorialFocus.Units(rat).AsContext()).Undimmed(), AimTipText, "AC", "critical hit"))
            await _s.WaitUntil(unit, () => !Aiming());
    }

    /// <summary>After a hero's first attack of a turn, once its menu is back with an action left.</summary>
    private async Task StrikeTip(StrikeInfo strike)
    {
        var hero = strike.Attacker;
        if (strike.IsReaction || !IsHero(hero) || !await MenuReady(hero)) return;
        if (hero.Combat.AttacksMadeThisTurn != 1 || (hero.Actions?.TotalActionsRemaining ?? 0) == 0 || !_claim(MapId)) return;
        await MenuTip(hero, MapId, "Strike", MapTip(hero), "multiple attack penalty (MAP)");
    }

    /// <summary>A tip beside a menu entry. It closes as the hero starts to aim or move, because the menu
    /// goes and the box would then float over the board.</summary>
    private async Task MenuTip(ICharacter hero, string id, string command, string text, params string[] gold)
    {
        using (_s.Step(id, TutorialFocus.Command(command).Undimmed(), text, gold))
            await _s.WaitUntil(hero, () => _s.Scene.Controller is not { Busy: false, Mode: PlayerTurnMode.Idle });
    }

    private bool IsHero(ICharacter unit) => ReferenceEquals(unit, _s.Player) || ReferenceEquals(unit, _s.Friend);

    /// <summary>Wait for the hero's menu; false for a hero the AI plays or one whose turn passed.</summary>
    private Task<bool> MenuReady(ICharacter hero)
        => _s.WaitUntil(hero, () => _s.Session.PlayerTurnActive && !_s.Session.IsAutobattling(hero)
            && !_s.Dialogue.IsShowing && _s.Scene.Controller is { Busy: false });
}
