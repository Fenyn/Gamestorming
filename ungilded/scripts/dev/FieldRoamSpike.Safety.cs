using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Fx;
using Ungilded.Story;
using Ungilded.Tutorial;
using Ungilded.Tutorial.Encounters;
using EncounterOutcome = Ungilded.Story.EncounterOutcome;

namespace Ungilded.Dev;

/// <summary>
/// The safety net (plan: design/onboarding/sewer_polish.md, A) on real roamer fights, played straight
/// through a fresh Prologue runner with no field. The heroes pass, the rats pass, and the spike deals
/// the blows through Health.TakeDamage at turn starts, so the runner's own pipeline presents them.
/// Fight A, lost: the Player drops and the Friend rescues him once; his second drop and a critical
/// hit stop at Dying 3 and a failed recovery check holds it there; the Friend drops with no rescuer,
/// the fight is lost and the Defeat banner holds the runner until Continue. Fight A again: both heroes
/// full, the kit as it was; the Player rescues the Friend, the Friend rescues the Player again; the
/// win plays Treat Wounds, whose three forced critical failures deal nothing and end the attempts.
/// These fights run on a copy of the net with Treat Wounds in place of the sewer's full heal, which
/// has its own check last (CheckFullHeal).
/// Fight B: the Player is still immune, and Treat Wounds goes ahead. The rescued hero's state and
/// fights C and D (a hero down at the win) are in FieldRoamSpike.Wake.cs. With <c>--safety-only</c>
/// the spike runs this part alone; rendered, it saves the Friend's draught mid-flight.
/// </summary>
public partial class FieldRoamSpike
{
    /// <summary>The d6 the three rescues roll, in order.</summary>
    [Export] public int[] RescueRolls { get; set; } = { 4, 3, 5 };

    /// <summary>Rounds every rat's turn is scripted to pass.</summary>
    [Export] public int PassRounds { get; set; } = 20;

    [Export] public string RescueShotFile { get; set; } = "safety_rescue.png";

    /// <summary>Fraction of the draught's flight at which the rendered shot is taken.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float RescueShotAt { get; set; } = 0.5f;

    /// <summary>The rendered shot of the Player binding the Friend, taken once the knot is tied.</summary>
    [Export] public string BindShotFile { get; set; } = "safety_bind.png";
    [Export] public float BindShotSeconds { get; set; } = 0.6f;

    private const string SafetyOnlyArg = "--safety-only";
    private const string PassLine = "(spike) holds.";

    private readonly record struct HeroState(int Hp, int Wounded, int Dying, bool Unconscious, bool Dead)
    {
        public override string ToString() => $"HP {Hp}, wounded {Wounded}, dying {Dying}{(Unconscious ? ", unconscious" : "")}{(Dead ? ", dead" : "")}";
    }

    private PrologueEncounterRunner _net = null!;
    private int _step;
    private readonly List<RecoveryCheckEvent> _recoveries = new();
    private readonly List<(ICharacter Fallen, ICharacter Rescuer, int Healed, int Lobs, int Wraps)> _rescues = new();
    private int _lobs, _wraps;
    private string _bannerButton = "";
    private bool _shootLob, _shootBind;
    private HeroState _afterFirstRescue, _afterRecovery, _friendRescued, _playerRescued;

    private static bool SafetyOnly => OS.GetCmdlineUserArgs().Contains(SafetyOnlyArg);

    private async Task CheckSafetyNet()
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        director.TitleScenePath = "";
        AddChild(director);
        director.Fade.SetOpaque(false);
        if (director.Runner is not PrologueEncounterRunner real)
        {
            Check("safety: the Prologue uses the real encounter runner", false);
            return;
        }
        _net = real;
        WatchOpening(real);
        Check("safety: the runner's net is the sewer's (rescue 1d6, dying cap 3, Defeat banner, HP carries over, no Treat Wounds)",
            real.Safety is { Rescue: true, RescueHealing: "1d6", MaxDying: 3, DefeatBanner: true, HealToFullAfterWin: false, TreatWoundsAfterWin: false });
        Check($"safety: the rescue holds {RescueLead} s on the drop and the Defeat button keeps its text ({real.Safety?.RescueLeadSeconds} s, '{real.Safety?.DefeatButtonText}')",
            real.Safety != null && Mathf.IsEqualApprox(real.Safety.RescueLeadSeconds, RescueLead)
            && real.Safety.DefeatButtonText == "Continue");
        real.HeroRescued += (fallen, rescuer, healed) => _rescues.Add((fallen, rescuer, healed, _lobs, _wraps));
        GetTree().NodeAdded += WatchRescueFx;
        try
        {
            var fight = new FieldEncounter("safety:a", "rats", 1, new[] { PrologueBestiary.SewerRatId, PrologueBestiary.SewerRatId });
            var sewer = real.Safety!;
            UseTreatWounds(real);
            string kit = await LoseFight(fight);
            await WinFight(fight, kit);
            await WaivedImmunity();
            await CheckWakeAndTreat();
            CheckOpening();
            var full = (SafetyNet)sewer.Duplicate();
            full.HealToFullAfterWin = true;
            real.Safety = full;
            await CheckFullHeal();
            real.Safety = sewer;
        }
        finally
        {
            StopWatchingOpening();
            GetTree().NodeAdded -= WatchRescueFx;
            director.QueueFree();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
    }

    /// <summary>Fight A, lost. Returns the Friend's kit at its start.</summary>
    private async Task<string> LoseFight(FieldEncounter fight)
    {
        string kit = "";
        await Prepare(fight, () =>
        {
            kit = _net.FriendKitText();
            _net.Player!.Health.DyingSystem.OnRecoveryCheck += _recoveries.Add;
            _shootProne = !Headless;
            _risenChecked = false;
            _net.Hooks.OnTurnStarted(LosingTurn);
        });
        var player = _net.Player!;
        var friend = _net.Friend!;
        var (outcome, banner, held) = await RunToEnd(fight);
        string log = _net.Scene!.LogText;
        int lobs = _lobs;
        _net.ReleaseField(fight);

        var first = _rescues.FirstOrDefault();
        Check($"safety: the Friend rescued the Player at once: {_afterFirstRescue} (d6 {RescueRolls[0]})",
            first.Fallen == player && first.Rescuer == friend && first.Healed == RescueRolls[0]
            && _afterFirstRescue == new HeroState(RescueRolls[0], 1, 0, false, false));
        Check($"safety: the rescue's log row is the heal row ({player.Name} regains {RescueRolls[0]} HP.)",
            log.Contains($"{player.Name} regains {RescueRolls[0]} HP."));
        Check($"safety: the Friend lobbed one draught and the heal played the Treat Wounds effect ({lobs} draughts, {first.Wraps} effects)",
            lobs == 1 && first.Lobs == 1 && first.Wraps >= 1);
        Check($"safety: the Player's second drop brought no second rescue ({_rescues.Count} rescues)",
            _rescues.Count(r => r.Fallen == player) == 1);
        var check = _recoveries.FirstOrDefault();
        Check($"safety: a second drop and a critical hit while dying stop at Dying 3, and a failed recovery check holds it ({_afterRecovery}; check {check?.Degree} to {check?.NewDyingValue})",
            _afterRecovery is { Dying: 3, Dead: false } && check is { Degree: DegreeOfSuccess.CriticalFailure, NewDyingValue: 3, Died: false });
        Check("safety: no rescue for the Friend while the Player is down", !_rescues.Any(r => r.Fallen == friend));
        Check($"safety: both heroes down lose the fight, and the Defeat banner holds the runner until its button, which reads '{_bannerButton}' (outcome {outcome}, banner {banner}, held {held})",
            outcome == EncounterOutcome.Defeat && banner && held && _bannerButton == _net.Safety?.DefeatButtonText);
        Check($"safety: the rescues spent no item ({kit})", _net.FriendKitText() == kit);
        CheckRisen();
        return kit;
    }

    private async Task LosingTurn(ICharacter unit)
    {
        var session = _net.Scene!.Session!;
        var player = _net.Player!;
        bool foe = unit.TeamId != 1;
        switch (_step)
        {
            case 0 when foe:
                _net.Hooks.ForceNextDice(RescueRolls[0]);
                NoteDrop();
                Hit(session, player, unit);
                _step++;
                break;
            // The rescued Player's own turn: how he woke, then one Pick Up per dropped item.
            case 1 when !foe && ReferenceEquals(unit, player) && !_risenChecked:
                _afterFirstRescue = StateOf(player);
                _risenChecked = true;
                await NoteRisen(session, player);
                await CheckPickUps(session, player);
                break;
            case 1 when foe && _risenChecked:
                _step++;
                Hit(session, player, unit);
                Hit(session, player, unit, critical: true);
                _net.Hooks.ForceNextD20(1);
                break;
            case 2 when _recoveries.Count == 0:
                // Each turn start drops unused dice: queue the recovery roll again.
                _net.Hooks.ForceNextD20(1);
                break;
            case 2 when foe:
                _afterRecovery = StateOf(player);
                Hit(session, _net.Friend!, unit);
                _step++;
                break;
        }
    }

    /// <summary>Fight A again, won.</summary>
    private async Task WinFight(FieldEncounter fight, string kit)
    {
        int rescuesBefore = _rescues.Count, lobsBefore = _lobs;
        bool fresh = false, capped = false, reset = false;
        string restart = "";
        await Prepare(fight, () =>
        {
            var heroes = new[] { _net.Player!, _net.Friend! };
            restart = string.Join("; ", heroes.Select(h => $"{h.Name} {StateOf(h)}"));
            fresh = heroes.All(h => StateOf(h) == new HeroState(h.Health.MaxHP, 0, 0, false, false));
            capped = heroes.All(h => h.Health.MaxDyingValue == 3);
            reset = _net.RescuedThisFight.Count == 0 && _net.CurrentAttempt == 2;
            _shootLob = _shootBind = !Headless;
            _net.Hooks.OnTurnStarted(WinningTurn);
        });
        Check($"safety: the restart has both heroes at full HP with no Dying or Wounded ({restart})", fresh);
        Check($"safety: the restart has the Friend's kit as it was ({_net.FriendKitText()})", _net.FriendKitText() == kit);
        Check("safety: the restart caps dying at 3 and has no rescue spent", capped && reset);

        var player = _net.Player!;
        var friend = _net.Friend!;
        _net.Scene!.EncounterFinished += ForceFumble;
        var (outcome, _, _) = await RunToEnd(fight);
        _net.Scene.EncounterFinished -= ForceFumble;
        string log = _net.Scene.LogText;
        int rescuedThisFight = _net.RescuedThisFight.Count;
        int playerAfter = player.Health.CurrentHP;
        _net.ReleaseField(fight);

        var rescues = _rescues.Skip(rescuesBefore).ToArray();
        Check($"safety: the Player rescued the Friend: {_friendRescued} (d6 {RescueRolls[1]}), with no draught",
            rescues.Length > 0 && rescues[0].Fallen == friend && rescues[0].Rescuer == player && rescues[0].Lobs == lobsBefore
            && _friendRescued == new HeroState(RescueRolls[1], 1, 0, false, false));
        Check($"safety: the rescue is back after the restart: the Friend rescued the Player again: {_playerRescued} (d6 {RescueRolls[2]})",
            rescues.Length > 1 && rescues[1].Fallen == player && rescues[1].Rescuer == friend && rescues[1].Lobs == lobsBefore + 1
            && _playerRescued == new HeroState(RescueRolls[2], 1, 0, false, false));
        Check($"safety: each hero was rescued once this fight ({rescuedThisFight})", rescuedThisFight == 2 && rescues.Length == 2);
        int wrapsBefore = rescuesBefore > 0 ? _rescues[rescuesBefore - 1].Wraps : 0;
        Check($"safety: each rescue played the Treat Wounds effect ({string.Join(", ", rescues.Select(r => r.Wraps))})",
            rescues.Length == 2 && rescues[0].Wraps > wrapsBefore && rescues[1].Wraps > rescues[0].Wraps);
        Check($"safety: the fight is won ({outcome})", outcome == EncounterOutcome.Victory);
        int tries = TriesIn(log, friend, player);
        Check($"safety: Treat Wounds ran after the win, stopped after {tries} critical failures, and they dealt nothing ({player.Name} HP {RescueRolls[2]} → {playerAfter})",
            log.Contains($"{friend.Name} uses Treat Wounds on {player.Name}") && log.Contains($"{player.Name} HP {RescueRolls[2]} → {RescueRolls[2]}")
            && playerAfter == RescueRolls[2] && tries == TreatTries);
    }

    private Task WinningTurn(ICharacter unit)
    {
        var session = _net.Scene!.Session!;
        bool foe = unit.TeamId != 1;
        switch (_step)
        {
            case 0 when foe:
                _net.Hooks.ForceNextDice(RescueRolls[1]);
                Hit(session, _net.Friend!, unit);
                _step++;
                break;
            case 1 when foe:
                _friendRescued = StateOf(_net.Friend!);
                _net.Hooks.ForceNextDice(RescueRolls[2]);
                Hit(session, _net.Player!, unit);
                _step++;
                break;
            case 2 when !foe:
                _playerRescued = StateOf(_net.Player!);
                KillFoes(session);
                _step++;
                break;
        }
        return Task.CompletedTask;
    }

    /// <summary>Fight B: the Player, hurt and still in his hour of immunity, is treated after the win.</summary>
    private async Task WaivedImmunity()
    {
        var fight = new FieldEncounter("safety:b", "rats", 2, new[] { PrologueBestiary.SewerRatId });
        bool immune = false;
        int before = 0;
        await Prepare(fight, () =>
        {
            var friend = _net.Friend!;
            var player = _net.Player!;
            before = player.Health.CurrentHP;
            immune = TreatWoundsResolver.IsImmune(friend, player, _net.Clock.Minute);
            _net.Hooks.OnTurnStarted(unit =>
            {
                if (unit.TeamId == 1 && _step++ == 0) KillFoes(_net.Scene!.Session!);
                return Task.CompletedTask;
            });
        });
        _net.Scene!.EncounterFinished += ForceSuccess;
        var (outcome, _, _) = await RunToEnd(fight);
        _net.Scene.EncounterFinished -= ForceSuccess;
        string log = _net.Scene.LogText;
        int after = _net.Player!.Health.CurrentHP;
        _net.ReleaseField(fight);
        Check($"safety: the next fight's Player is hurt and within the hour of immunity (HP {before}, immune {immune})",
            immune && before < _net.Player.Health.MaxHP);
        Check($"safety: Treat Wounds after that win ignored the immunity and healed him (HP {before} → {after}, {outcome})",
            outcome == EncounterOutcome.Victory && log.Contains($"{_net.Friend!.Name} uses Treat Wounds on {_net.Player.Name}") && after > before);
    }

    private void ForceFumble(BattleResult _) => _net.Hooks.ForceNextD20(Enumerable.Repeat(1, TreatTries).ToArray());

    private void ForceSuccess(BattleResult _) => _net.Hooks.ForceNextD20(20);

    /// <summary>Prepare <paramref name="fight"/> on the safety runner; <paramref name="ready"/> runs as
    /// the first turn is held, after the runner's own hooks: heroes and rats pass every turn.</summary>
    private async Task Prepare(FieldEncounter fight, Action ready)
    {
        _step = 0;
        void Held(int _)
        {
            var hooks = _net.Hooks;
            hooks.AutoPass(_net.Player!, PassLine);
            hooks.AutoPass(_net.Friend!, PassLine);
            foreach (var foe in _net.Scene!.Session!.Team2)
                for (int round = 1; round <= PassRounds; round++) hooks.ScriptEnemyTurn(foe, round, new ScriptedTurn().EndTurn());
            ready();
        }
        _net.Prepared += Held;
        try { await _net.PrepareField(fight); }
        finally { _net.Prepared -= Held; }
    }

    /// <summary>Run the prepared fight to its result; press Continue on the result banner and note
    /// whether the runner was still waiting on it.</summary>
    private async Task<(EncounterOutcome? Outcome, bool Banner, bool Held)> RunToEnd(FieldEncounter fight)
    {
        var run = _net.RunField(fight);
        var scene = _net.Scene!;
        bool banner = false, held = false;
        for (float waited = 0; !run.IsCompleted && waited < WaitTimeoutSeconds; waited += (float)GetProcessDeltaTime())
        {
            if (scene.ResultShowing && !banner)
            {
                banner = true;
                _bannerButton = scene.ResultButtonText;
                for (int i = 0; i < PressGapFrames * 3; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                held = !run.IsCompleted;
                scene.ContinueResult();
            }
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        Check($"safety: {fight.Id} ended before the timeout", run.IsCompleted);
        return (run.IsCompleted ? run.Result : null, banner, held);
    }

    private static void Hit(CombatSession session, ICharacter target, ICharacter source, bool critical = false)
        => session.Run(() => target.Health.TakeDamage(new DamageResult
        {
            TotalDamage = Math.Max(1, target.Health.CurrentHP),
            DamageType = DamageType.Piercing,
            Source = source,
            WasCritical = critical,
        }));

    private static void KillFoes(CombatSession session)
    {
        foreach (var foe in session.Team2.Where(f => f.Health is { IsDead: false }).ToArray())
            Hit(session, foe, session.Team1[0]);
    }

    private static HeroState StateOf(ICharacter hero) => new(
        hero.Health.CurrentHP,
        hero.Conditions.GetConditionValue(Condition.Wounded),
        hero.Conditions.GetConditionValue(Condition.Dying),
        hero.Conditions.HasCondition(Condition.Unconscious),
        hero.Health.IsDead);

    private void WatchRescueFx(Node node)
    {
        if (node is TreatWounds wrap)
        {
            _wraps++;
            if (!_shootBind) return;
            _shootBind = false;
            wrap.Ready += () => _ = ShootAfter(BindShotSeconds, BindShotFile);
            return;
        }
        if (node is not FlaskThrow flask) return;
        _lobs++;
        NoteLob();
        if (!_shootLob) return;
        _shootLob = false;
        flask.Ready += () => _ = ShootAfter(flask.FlightSeconds * RescueShotAt, RescueShotFile);
    }

    private async Task ShootAfter(float seconds, string file)
    {
        await WaitSeconds(seconds);
        await Shot(file);
    }

    /// <summary>A net that heals after a won fight: both heroes at full HP with no Medicine check. The
    /// fight is won with the Friend hurt and the Player at 0 HP after his one rescue.</summary>
    private async Task CheckFullHeal()
    {
        var fight = new FieldEncounter("safety:full", "rats", 9, new[] { PrologueBestiary.SewerRatId });
        await Prepare(fight, () => _net.Hooks.OnTurnStarted(unit => DownAtWin(unit, _net.Player!)));
        var heroes = new ICharacter[] { _net.Player!, _net.Friend! };
        string atWin = "";
        bool hurt = false;
        void Hurt(BattleResult result)
        {
            _net.Scene!.Session!.Run(() => heroes[1].Health.SetCurrentHP(heroes[1].Health.MaxHP - 5));
            hurt = heroes[0].Health.CurrentHP == 0 && heroes[1].Health.CurrentHP < heroes[1].Health.MaxHP;
            atWin = string.Join("; ", heroes.Select(h => $"{h.Name} {StateOf(h)}"));
        }
        _net.Scene!.EncounterFinished += Hurt;
        long minute = _net.Clock.Minute;
        var (outcome, _, _) = await RunToEnd(fight);
        _net.Scene.EncounterFinished -= Hurt;
        string log = _net.Scene.LogText;
        string rail = RailMarks(heroes[0]);
        _net.ReleaseField(fight);
        Check($"full heal: the fight is won with the Player down and the Friend hurt ({atWin}; {outcome})", hurt && outcome == EncounterOutcome.Victory);
        Check($"full heal: both heroes end it at full HP with no Dying or Wounded ({string.Join("; ", heroes.Select(h => $"{h.Name} {StateOf(h)}"))})",
            heroes.All(h => StateOf(h) == new HeroState(h.Health.MaxHP, 0, 0, false, false)));
        Check("full heal: the log has each HP pair, no Treat Wounds and no Medicine check",
            heroes.All(h => log.Contains($"→ {h.Health.MaxHP}")) && log.Contains($"{heroes[0].Name} HP 0 → {heroes[0].Health.MaxHP}")
            && !log.Contains("Treat Wounds") && !log.Contains(Medicine));
        Check($"full heal: no time passes and the rail drops Wounded and Dying ({_net.Clock.Minute - minute} minutes, '{rail}')",
            _net.Clock.Minute == minute && !rail.Contains(nameof(Condition.Wounded)) && !rail.Contains(nameof(Condition.Dying)));
    }

    /// <summary>Give the runner a copy of its net with Treat Wounds after a win, the rule for later areas.</summary>
    private void UseTreatWounds(PrologueEncounterRunner runner)
    {
        var net = (SafetyNet)runner.Safety!.Duplicate();
        net.HealToFullAfterWin = false;
        net.TreatWoundsAfterWin = true;
        net.TreatWoundsTries = TreatTries;
        net.WaiveTreatWoundsImmunity = true;
        net.HarmlessTreatWoundsCriticalFailure = true;
        runner.Safety = net;
    }
}
