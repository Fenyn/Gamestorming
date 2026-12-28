using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Core;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// The guidance of Story mode's rat fights. Encounter 1 walks the heroes through their first turns:
/// the action squares, Stride, Strike, the roll, the multiple attack penalty and flanking. Each step
/// opens only when the board makes it true for the hero whose turn it is, so the order follows the
/// fight. Encounter 2 has the HP tip for a hurt hero, and the flanking step if Encounter 1 ended before it was due.
/// Every tip restricts nothing, forces no die, and closes when the hero goes on, the turn ends or its
/// box is clicked. Each shows once per run, retries included, and none shows for a hero on autobattle.
/// </summary>
internal sealed class FightTips
{
    internal const string ActionsId = "fight_actions";
    internal const string MoveId = "fight_move";
    internal const string StrikeId = "fight_strike";
    internal const string AimId = "fight_aim";
    internal const string MapId = "fight_map";
    internal const string FlankingId = "fight_flanking";
    internal const string HpId = "fight_hp";

    internal const string AimTipText = "A Strike rolls a d20 and adds your attack bonus. A total that meets the target's AC hits. "
        + "Beating the AC by 10 is a critical hit: double damage.";

    internal const string FlankTip = "Allies on opposite sides of an enemy flank it. A flanked enemy is off-guard: "
        + "-2 AC against their melee attacks.";

    internal const string HpTip = "At 0 HP a hero is Dying. HP carries over between fights. Items and Treat Wounds in the Esc menu restore it.";

    private const int GuidedFight = 1;
    private const int SecondFight = 2;
    private const int FeetPerTile = 5;

    /// <summary>The actions a turn starts with: the actions step opens before any is spent.</summary>
    private const int FullTurn = 3;

    /// <summary>A Stride to the flank and a Strike from it.</summary>
    private const int FlankMoveActions = 2;

    private readonly EncounterStage _s;
    private readonly Func<string, bool> _claim;

    /// <summary>The steps already claimed in this fight, so a later look at the board skips them.</summary>
    private readonly HashSet<string> _done = new();

    private FightTips(EncounterStage stage, Func<string, bool> claim)
    {
        _s = stage;
        _claim = claim;
    }

    /// <summary>Register the tips on the stage's hooks. Other fights get none.</summary>
    /// <param name="claim">True the first time a tip id is asked for in a run.</param>
    public static void Arm(EncounterStage stage, Func<string, bool> claim)
    {
        if (stage.Index is not (GuidedFight or SecondFight)) return;
        var tips = new FightTips(stage, claim);
        Func<ICharacter, Task> turn = stage.Index == GuidedFight ? tips.GuideTurn : tips.SecondFightTurn;
        stage.Hooks.OnTurnStarted(unit => { if (tips.IsHero(unit)) Run(() => turn(unit)); return Task.CompletedTask; });
    }

    /// <summary>The Stride step with the hero's Speed.</summary>
    internal static string MoveTip(ICharacter hero)
        => $"The rat is out of melee reach. Stride moves a hero up to their Speed: {StatsCalculator.GetEffectiveSpeed(hero)} feet.";

    /// <summary>The Strike step with the reach of the hero's weapon.</summary>
    internal static string StrikeTip(int reachTiles)
        => $"A melee Strike needs an enemy within reach: {reachTiles * FeetPerTile} feet with this weapon. The rat is in reach.";

    /// <summary>The MAP step with the penalties of the weapon the hero strikes with, after one attack.</summary>
    internal static string MapTip(ICharacter hero)
    {
        int second = hero.Combat.GetCurrentMAP(agileWeapon: WeaponAttackCalculator.ResolveWeapon(hero).IsAgile);
        return $"A second attack in the same turn takes the multiple attack penalty (MAP): {second}. "
            + $"Any after that take {second * 2}. The penalty ends with the turn.";
    }

    /// <summary>Play a tip beside the fight: combat does not wait for it.</summary>
    private static async void Run(Func<Task> tip)
    {
        try { await tip(); }
        catch (OperationCanceledException) { }
        catch (Exception e) { Godot.GD.PushError($"[FightTips] {e}"); }
    }

    // ---------------------------------------------------------------- Encounter 1

    /// <summary>One hero turn: whenever the menu is up, the first step that is true now and has not
    /// shown. What the hero does unprompted counts as learned.</summary>
    private async Task GuideTurn(ICharacter hero)
    {
        var rat = _s.Enemy(PrologueMaps.RatAnchor);
        while (await Ready(hero))
        {
            var mode = _s.Scene.Controller!.Mode;
            if (mode == PlayerTurnMode.SelectingStrike)
            {
                Claim(StrikeId);
                if (Claim(AimId)) await AimStep(hero, rat);
            }
            else if (mode == PlayerTurnMode.Moving) Claim(MoveId);
            else if (mode == PlayerTurnMode.Idle && rat.Health?.IsAlive == true && await MenuStep(hero, rat)) continue;

            int actions = Actions(hero);
            if (!await _s.WaitUntil(hero, () => Actions(hero) != actions || _s.Scene.Controller?.Mode != mode)) return;
        }
    }

    /// <summary>Open the step the board calls for beside the menu; false when none is due.</summary>
    private async Task<bool> MenuStep(ICharacter hero, ICharacter rat)
    {
        if (Actions(hero) == FullTurn && Claim(ActionsId))
        {
            await ShowInMenu(hero, ActionsId, Menu(TutorialFocus.ActionPips(hero), hero, rat), Encounter1Script.ActionsTip, "3 actions");
            return true;
        }
        int reach = 0;
        bool inReach = false;
        _s.Session.Run(() =>
        {
            inReach = FlankingRules.CanThreaten(hero, out reach) && FlankingRules.Threatens(hero, rat);
        });
        if (inReach && hero.Combat.AttacksMadeThisTurn == 1 && Claim(MapId))
            await ShowInMenu(hero, MapId, Menu(TutorialFocus.Command("Strike"), hero, rat), MapTip(hero), "multiple attack penalty (MAP)");
        // Flanking waits until a hero has aimed a Strike or read about it: reach comes first.
        else if (_done.Contains(StrikeId) && await FlankStep(hero, rat, "the rat")) return true;
        else if (inReach && hero.Combat.AttacksMadeThisTurn == 0 && Claim(StrikeId))
            await ShowInMenu(hero, StrikeId, Menu(TutorialFocus.Command("Strike"), hero, rat), StrikeTip(reach), "Strike", "reach");
        else if (!inReach && Claim(MoveId))
            await ShowInMenu(hero, MoveId, Menu(TutorialFocus.Command("Move"), hero, rat), MoveTip(hero), "Stride");
        else return false;
        return true;
    }

    /// <summary>A menu part with the box level with it, clear of the rat and both heroes.</summary>
    private TutorialFocus Menu(TutorialFocus part, ICharacter hero, ICharacter rat)
        => (part + TutorialFocus.Units(rat, hero, Other(hero)).AsContext()) with { Beside = true };

    /// <summary>A tip that stays while the menu does. It closes as the hero starts to aim or move,
    /// because the menu goes and the box would then float over the board.</summary>
    private async Task ShowInMenu(ICharacter hero, string id, TutorialFocus focus, string text, params string[] gold)
    {
        using (_s.Step(id, focus.Undimmed(), text, gold))
            await _s.WaitUntil(hero, () => Closed(id) || !MenuUp);
    }

    /// <summary>How the roll works, beside the held attack preview, until the aim ends.</summary>
    private async Task AimStep(ICharacter hero, ICharacter rat)
    {
        using (_s.Step(AimId, (TutorialFocus.AttackPreview(rat) + TutorialFocus.Units(rat).AsContext()).Undimmed(), AimTipText, "AC", "critical hit"))
            await _s.WaitUntil(hero, () => Closed(AimId) || _s.Scene.Controller is not { Busy: false, Mode: PlayerTurnMode.SelectingStrike });
    }

    /// <summary>The flanking rule, when the hero flanks the rat now or can Stride to a tile that does and
    /// still Strike. False when neither holds or the step has shown.</summary>
    private async Task<bool> FlankStep(ICharacter hero, ICharacter rat, string name)
    {
        if (_done.Contains(FlankingId)) return false;
        bool flanks = false;
        _s.Session.Run(() => flanks = FlankingRules.IsFlankingAttacker(rat, hero));
        var tile = !flanks && Actions(hero) >= FlankMoveActions ? FlankTile(hero, rat) : null;
        if (!flanks && tile == null || !Claim(FlankingId)) return false;
        if (tile is { } gold) await ShowFlankTile(hero, rat, gold, $"{FlankTip} The white tile flanks {name}.");
        else await ShowInMenu(hero, FlankingId, TutorialFocus.Units(rat), $"{FlankTip} You flank {name} now.", "flank", "off-guard");
        return true;
    }

    /// <summary>The rule beside the white tile. The tile is a hint: every move stays open. It stays lit
    /// through the move order, also after a click closes the box.</summary>
    private async Task ShowFlankTile(ICharacter hero, ICharacter rat, PF2eVec tile, string text)
    {
        bool Moved() => !_s.Session.PlayerTurnActive || _s.Scene.Controller is not { Busy: false, Mode: PlayerTurnMode.Idle or PlayerTurnMode.Moving };
        _s.HintMoveTo(new[] { tile });
        try
        {
            var focus = (TutorialFocus.GuideTiles + TutorialFocus.Units(rat, hero, Other(hero)).AsContext()).Undimmed();
            using (_s.Step(FlankingId, focus, text, "flank", "off-guard"))
                await _s.WaitUntil(hero, () => Closed(FlankingId) || Moved());
            await _s.WaitUntil(hero, Moved);
        }
        finally { _s.ClearMove(); }
    }

    /// <summary>The nearest tile one Stride away from which the hero flanks the rat with the other hero.</summary>
    private PF2eVec? FlankTile(ICharacter hero, ICharacter rat)
    {
        var exec = _s.Session.PlayerActions;
        var reachable = exec.GetReachableTiles(hero);
        var tiles = new List<PF2eVec>();
        _s.Session.Run(() =>
        {
            int width = PF2e.Mounted.MountedRules.OccupiedSpace(hero).Item2;
            tiles.AddRange(reachable.Where(t => FlankingRules.WouldFlankFrom(rat, hero, t, width)));
        });
        return tiles.OrderBy(t => exec.GetPathTo(hero, t)?.Count ?? int.MaxValue)
            .ThenBy(t => t.x).ThenBy(t => t.y).Cast<PF2eVec?>().FirstOrDefault();
    }

    // ---------------------------------------------------------------- Encounter 2

    private async Task SecondFightTurn(ICharacter hero)
    {
        if (!await Ready(hero)) return;
        if (hero.Health.CurrentHP < hero.Health.MaxHP && Claim(HpId))
            await _s.StepUntilSpent(hero, HpId, TutorialFocus.HpBar(hero).Undimmed(), HpTip, "HP", "Dying");
        while (!_done.Contains(FlankingId) && await Ready(hero))
        {
            if (MenuUp)
                foreach (var rat in _s.Enemies.Where(e => e.Health?.IsAlive == true).ToArray())
                    if (await FlankStep(hero, rat, rat.Name)) return;
            int actions = Actions(hero);
            if (!await _s.WaitUntil(hero, () => Actions(hero) != actions)) return;
        }
    }

    // ---------------------------------------------------------------- Shared

    private bool Claim(string id) => _done.Add(id) && _claim(id);

    /// <summary>True once the tip's box is closed, by a click or a step that ended.</summary>
    private bool Closed(string id) => _s.Popup.Current is not { } tip || tip.Id != id || tip.Closed;

    private static int Actions(ICharacter hero) => hero.Actions?.TotalActionsRemaining ?? 0;

    private bool IsHero(ICharacter unit) => ReferenceEquals(unit, _s.Player) || ReferenceEquals(unit, _s.Friend);

    private ICharacter Other(ICharacter hero) => ReferenceEquals(hero, _s.Player) ? _s.Friend : _s.Player;

    /// <summary>Wait until the hero can give an order; false when the turn or the fight ended first.
    /// A hero the AI plays never gets there.</summary>
    private Task<bool> Ready(ICharacter hero)
        => _s.WaitUntil(hero, () => _s.Session.PlayerTurnActive && !_s.Session.IsAutobattling(hero)
            && !_s.Dialogue.IsShowing && _s.Scene.Controller is { Busy: false } controller
            && (controller.Mode != PlayerTurnMode.Idle || MenuUp));

    /// <summary>True while the command menu is on screen. It leaves as End Turn is picked, some time
    /// before the turn passes.</summary>
    private bool MenuUp => _s.Session.PlayerTurnActive && _s.Scene.CommandBar.MenuRect.HasArea()
        && _s.Scene.Controller is { Busy: false, Mode: PlayerTurnMode.Idle };
}
