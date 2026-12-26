using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Tutorial;

namespace Ungilded.Dev;

/// <summary>Developer room: pick two sides, start the fight on an empty board, and make a creature use any of its
/// abilities during a hero's turn. Open it from the F9 menu or run brawl_room.tscn.</summary>
public partial class BrawlRoom : Node
{
    [Export] public PackedScene CombatScene { get; set; } = null!;
    [Export] public string LineupPath { get; set; } = "user://brawl_room.cfg";
    [Export] public int Seed { get; set; } = 20260804;
    /// <summary>Hit Points every unit gets while "Nobody dies" is on.</summary>
    [Export] public int UndyingHp { get; set; } = 900;
    [Export] public NodePath ReporterPath { get; set; } = "/root/BugReporter";

    private const string ReporterKey = "brawl_room";
    private readonly Dictionary<ICharacter, int> _maxHp = new();
    private BrawlRoster _roster = null!;
    private BrawlLineup _lineup = null!;
    private BrawlSetupPanel _setup = null!;
    private BrawlFightPanel _fight = null!;
    private CombatScene? _combat;
    private BrawlTrigger? _trigger;
    private TutorialHooks _hooks = new();
    private bool _playing;
    private string _last = "";
    private int _living;

    public CombatScene? Combat => _combat;
    public BrawlFightPanel FightPanel => _fight;
    public bool ReadyToAct => CanAct;

    /// <summary>Dev use: what pressing the ability's button does.</summary>
    public Task Press(ICharacter creature, BrawlAbility ability, ICharacter target) => PlayAbility(creature, ability, target, BrawlRolls.Favourable);

    public override void _Ready()
    {
        _setup = GetNode<BrawlSetupPanel>("%SetupPanel");
        _fight = GetNode<BrawlFightPanel>("%FightPanel");
        _roster = new BrawlRoster(DataManager.Instance);
        _lineup = BrawlLineup.Load(LineupPath, id => _roster.Find(id) != null);

        _setup.FightRequested += lineup => { lineup.Save(LineupPath); StartFight(lineup); };
        _fight.AbilityPressed += (creature, ability, target, rolls) => _ = PlayAbility(creature, ability, target, rolls);
        _fight.HoldPressed += (creature, target) => _ = Act("Grab", trigger => trigger.Hold(creature, target));
        _fight.KillPressed += creature => _ = Act("Kill", trigger => trigger.Kill(creature));
        _fight.RestartPressed += () => StartFight(_lineup);
        _fight.PartiesPressed += OpenSetup;
        _fight.OptionsChanged += ApplyOptions;
        GetNodeOrNull(ReporterPath)?.Call("add_state_provider", ReporterKey, Callable.From(ReportState));
        OpenSetup();
    }

    public override void _ExitTree() => GetNodeOrNull(ReporterPath)?.Call("remove_state_provider", ReporterKey);

    public override void _Process(double delta)
    {
        if (_combat?.Session is not { } session || !_fight.Visible) return;
        int living = session.Team1.Concat(session.Team2).Count(c => !c.Health.IsDead);
        if (living != _living) { _living = living; ApplyOptions(); _fight.Refresh(); }
        _fight.SetReady(CanAct);
    }

    private bool CanAct => !_playing && _combat is { IsPlayerTurn: true, ReactionPromptOpen: false, IntroPlaying: false }
        && _combat.Controller is { Busy: false } && _combat.Session!.PlayerTurnActive;

    /// <summary>Open the fight with the encounter intro.</summary>
    [Export] public bool PlaysIntro { get; set; }

    public void StartFight(BrawlLineup lineup)
    {
        _lineup = lineup;
        if (_roster.Build(lineup, Seed) is not { } setup) { GD.PushError($"[Brawl] no '{lineup.Biome}' map for seed {Seed}."); return; }
        CloseFight();
        _combat = CombatScene.Instantiate<CombatScene>();
        _combat.EncounterIntroEnabled = PlaysIntro;
        _combat.ResultBannerEnabled = false;
        _combat.AutoEndTurn = false;
        _combat.Tutorial = _hooks = new TutorialHooks();
        _combat.EncounterFinished += _ => _fight.Status = "Fight over";
        AddChild(_combat);
        _combat.StartEncounter(setup);
        _trigger = new BrawlTrigger(_combat);
        _last = "";
        _living = 0;
        _setup.Hide();
        _fight.Show();
        _fight.Bind(_combat.Session!);
    }

    private void OpenSetup()
    {
        CloseFight();
        _fight.Hide();
        _setup.Open(_roster, _lineup);
    }

    private void CloseFight()
    {
        _playing = false;
        _maxHp.Clear();
        if (_combat == null) return;
        RemoveChild(_combat);
        _combat.QueueFree();
        _combat = null;
    }

    private Task PlayAbility(ICharacter creature, BrawlAbility ability, ICharacter target, BrawlRolls rolls) => Act(ability.Name, async trigger =>
    {
        _fight.Status = _last = await trigger.Play(creature, ability, target, rolls);
        GD.Print($"[Brawl] {creature.Name}: {_last}");
    }, endTurn: ability.Cue == BrawlCue.TurnEnds);

    private async Task Act(string name, Func<BrawlTrigger, Task> work, bool endTurn = false)
    {
        if (!CanAct) return;
        var combat = _combat!;
        var controller = combat.Controller!;
        _playing = true;
        _fight.Status = name;
        SetBusy(controller, true);
        try { await work(_trigger!); }
        catch (OperationCanceledException) { }
        catch (Exception error)
        {
            GD.PushError(error.ToString());
            if (combat == _combat) _fight.Status = _last = $"{name}: {(error.InnerException ?? error).Message}";
        }
        if (combat != _combat || !IsInstanceValid(combat)) return;
        _playing = false;
        SetBusy(controller, false);
        if (!combat.IsPlayerTurn || !combat.Session!.PlayerTurnActive) return;
        combat.Session.Run(() => combat.Session.CurrentActor?.Actions.RefillActions());
        controller.RefreshState();
        if (endTurn) controller.EndTurn();
    }

    /// <summary>The board and the hero's menu wait while the creature acts, as they do for the hero's own action.</summary>
    private static void SetBusy(PlayerTurnController controller, bool busy)
        => typeof(PlayerTurnController).GetMethod("SetBusy", BindingFlags.Instance | BindingFlags.NonPublic)!.Invoke(controller, new object[] { busy });

    private void ApplyOptions()
    {
        if (_combat?.Session is not { } session) return;
        session.Run(() =>
        {
            foreach (var unit in session.Team1.Concat(session.Team2).Where(u => !u.Health.IsDead))
            {
                if (unit.CreatureStats != null)
                {
                    if (_fight.CreaturesAct) _hooks.ClearAutoPass(unit);
                    else _hooks.AutoPass(unit, $"{unit.Name} waits.");
                }
                if (_fight.NobodyDies && _maxHp.TryAdd(unit, unit.Health.MaxHP)) unit.Health.OverrideMaxHP(Math.Max(UndyingHp, unit.Health.MaxHP));
                else if (!_fight.NobodyDies && _maxHp.Remove(unit, out int hp)) unit.Health.OverrideMaxHP(hp);
            }
        });
        if (CanAct) _combat.Controller!.RefreshState();
    }

    private Godot.Collections.Dictionary ReportState() => new()
    {
        ["allies"] = _lineup.Allies.ToArray(),
        ["enemies"] = _lineup.Enemies.ToArray(),
        ["hero_level"] = _lineup.HeroLevel,
        ["board"] = _lineup.Biome,
        ["creature"] = _fight.Creature?.Name ?? "",
        ["last_ability"] = _last,
    };
}
