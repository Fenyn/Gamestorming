using System;
using System.Linq;
using Godot;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Terrain;
using PF2e.Core;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector : Node3D
{
    [Export] public PackedScene CombatScene { get; set; } = null!;
    /// <summary>Covers the build of a fight's board.</summary>
    [Export] public PackedScene LoadingScene { get; set; } = null!;
    [Export] public PackedScene ButtonScene { get; set; } = null!;
    [Export] public PackedScene LabelScene { get; set; } = null!;
    [Export] public PackedScene ActionDetailScene { get; set; } = null!;
    [Export] public PackedScene GrantedDetailScene { get; set; } = null!;
    [Export] public PackedScene DetailFieldGroupScene { get; set; } = null!;
    [Export] public PackedScene EquipmentFieldGroupScene { get; set; } = null!;
    [Export] public PackedScene TagListScene { get; set; } = null!;
    [Export(PropertyHint.File, "*.tscn")] public string TitleScenePath { get; set; } = "";
    [Export] public string SavePath { get; set; } = "user://freeplay.json";
    [Export] public int RunLevelXp { get; set; } = 160;
    [Export] public int[] PartyWinsPerLevel { get; set; } = System.Linq.Enumerable.ToArray(FreeplayRules.DefaultPartyWinsPerLevel);
    [Export] public int StartingLevelXp { get; set; } = 1200;
    [Export] public int MaximumLevel { get; set; } = 10;
    [Export] public int FeatCost { get; set; } = 3;
    [Export] public int HeroCost { get; set; } = 8;
    [Export] public int PotionCost { get; set; } = 4;
    [Export] public int WeaponCost { get; set; } = 8;
    [Export] public int RuneCost { get; set; } = 35;
    [Export] public int PlayingCardCost { get; set; } = 1;
    [Export] public int TravelRestHours { get; set; } = 8;
    [Export] public int CampRestHours { get; set; } = 4;
    public FreeplaySession Session { get; private set; } = null!;
    public CombatScene? ActiveCombat => _combat;
    private FreeplaySave _save = null!;
    private CombatScene? _combat;
    private CanvasLayer _ui = null!;
    private VBoxContainer _left = null!, _middle = null!, _right = null!;
    private HBoxContainer _footer = null!;
    private Label _heading = null!, _notice = null!;
    private FreeplayMap _map = null!;
    private SquadAssembly _assembly = null!;
    private Control _runScreen = null!;
    private string _selectedHero = "player";
    private bool _loaded;
    private bool _combatFinished;

    public override void _Ready()
    {
        Ungilded.Audio.SoundBoard.Instance?.EnterScene("freeplay");
        _ui = GetNode<CanvasLayer>("%FreeplayUI");
        _left = GetNode<VBoxContainer>("%LeftRows"); _middle = GetNode<VBoxContainer>("%MiddleRows");
        _right = GetNode<VBoxContainer>("%RightRows"); _footer = GetNode<HBoxContainer>("%Footer");
        _heading = GetNode<Label>("%Heading"); _notice = GetNode<Label>("%Notice");
        WireRunHeader();
        _map = GetNode<FreeplayMap>("%WorldMap"); _map.TravelRequested += id => Travel(id, overFrames: true);
        _assembly = GetNode<SquadAssembly>("%SquadAssembly");
        _runScreen = GetNode<Control>("%Screen");
        _assembly.EditRequested += slot => Guard(() => ShowCharacter(Session.Progress.Party[slot]));
        _assembly.ReadinessRequested += slot => Guard(() => ShowReadyChoice(Session.Progress.Party[slot]));
        _assembly.EquipmentRequested += (slot, equipment) => Guard(() => ShowEquipment(Session.Progress.Party[slot], equipment));
        _assembly.SpellbookRequested += slot => Guard(() => ShowSpellbook(Session.Progress.Party[slot]));
        _assembly.SpellRankRequested += rank => Guard(() => ShowSpellbook(_selectedHero, rank));
        _assembly.ReplaceRequested += slot => Guard(() => ShowRoster(slot));
        _assembly.DepartRequested += () => Guard(Embark);
        _assembly.BackRequested += () => Guard(_campBack ?? ShowCamp);
        _assembly.UnlocksRequested += () => Guard(ShowUnlocks);
        _assembly.HeroesRequested += () => Guard(() => ShowRoster());
        _assembly.BlueprintsRequested += () => Guard(ShowBlueprints);
        _assembly.AchievementsRequested += () => Guard(() => ShowAchievements());
        _assembly.BestiaryRequested += () => Guard(() => ShowBestiary());
        WireCharacterEditor();
        _assembly.TitleRequested += () => Guard(() => { Save(); GetTree().ChangeSceneToFile(TitleScenePath); });
        GetNode<Button>("%TitleButton").Pressed += () => Guard(() =>
        { if (_loaded) Save(); GetTree().ChangeSceneToFile(TitleScenePath); });
        if (_loading == null) Guard(() => new StagedWork(OpenSteps()).Finish());
        else _ = OpenBehindLoading(_loading);
    }
    /// <summary>Every map screen handler runs here, with its fault shown.</summary>
    private void Guard(Action action)
    {
        try
        {
            action();
        }
        catch (Exception e) { ShowFault(e); }
    }
    private void ShowFault(Exception e)
    {
        GD.PushError($"[Freeplay] {e}"); _notice.Text = e.Message; _ui.Visible = true;
        if (_assembly.Visible) _assembly.ShowError(e.Message);
    }
    public void Save() => _save.Write(Session.Progress);
    private void Clear()
    {
        foreach (var container in new Node[] { _left, _middle, _right, _footer })
            foreach (var child in container.GetChildren()) { container.RemoveChild(child); child.QueueFree(); }
        _map.Visible = false; _ui.Visible = true;
        _assembly.SetActive(false); _runScreen.Visible = true;
        _notice.Text = Session.Notice;
        if (Session.Progress.Run == null) CloseField();
        ResetRunChrome();
    }
    private Label Text(Node parent, string text, string tooltip = "")
    {
        var label = LabelScene.Instantiate<Label>(); label.Text = text; label.TooltipText = tooltip;
        parent.AddChild(label); return label;
    }
    private Button Button(Node parent, string text, Action action, string tooltip = "", bool disabled = false)
    {
        var button = ButtonScene.Instantiate<Button>(); button.Text = text; button.TooltipText = tooltip;
        button.Disabled = disabled; button.Pressed += () => Guard(action); parent.AddChild(button); return button;
    }
    public void Embark()
    {
        if (Dungeon == null) Session.Start(Random.Shared.Next());
        else Session.StartDungeon(Random.Shared.Next(), Dungeon.Floors, Dungeon.RoomsPerFloor);
        Save(); ShowRun();
    }
    public void Travel(int id) => Travel(id, overFrames: false);
    private void Travel(int id, bool overFrames) => Guard(() =>
    {
        if (!Session.Travel(id)) return;
        Save();
        if (Session.Run.Defeated) { ShowRun(); return; }
        if (Session.Run.Current!.Kind is FreeplayNodeKind.Battle or FreeplayNodeKind.Boss) StartFight(overFrames);
        else ShowRun();
    });
    /// <param name="overFrames">Build the board behind the loading screen.</param>
    private void StartFight(bool overFrames = false)
    {
        if (overFrames) _ = OpenOverFrames();
        else OpenFight(PrepareFight());
    }
    private CombatSetup PrepareFight()
    {
        if (_combat == null)
        {
            _combat = CombatScene.Instantiate<CombatScene>(); AddChild(_combat);
            _combat.EncounterFinished += result =>
            {
                // Persist the result but release the encounter before rebuilding any heroes.
                _combatFinished = true;
                SetPauseAbandon(false);
                Session.Run.PendingOutcome = result == BattleResult.Team1Wins;
                Session.KeepHazards(_fightHazards);
                _fightHazards = Array.Empty<Ungilded.Hazards.HazardSite>();
                Session.Capture(); Save();
                _combat.ShowRewards(CombatRewards(Session.Run.PendingOutcome == true));
            };
            _combat.ResultsContinued += ContinueCombat;
        }
        _combatFinished = false;
        _combat.Journal = Session.Journal;
        Session.ReleasePartyForCombat();
        var setup = Session.Run.Dungeon is { } dungeon ? DungeonFight(dungeon)
            : FreeplayEncounters.Build(DataManager.Instance, Session.Run, Session.Heroes, Session.FieldMounts());
        return setup with { Music = FightMusic };
    }

    /// <summary>The score of the fight the party is in.</summary>
    private string FightMusic => Session.Run.Current?.Kind == FreeplayNodeKind.Boss ? "boss" : "battle";

    private async System.Threading.Tasks.Task OpenOverFrames()
    {
        var run = Session.Run;
        await Ungilded.UI.LoadingScreen.Cover(LoadingScene, GetTree(), async progress =>
        {
            CombatSetup? setup = null;
            Guard(() => setup = PrepareFight());
            if (setup == null) return;
            try { await _combat!.BuildBoardAhead(setup, LoadingFrameMs, steps => progress(BoardShare(steps))); }
            catch (Exception e) { GD.PushError($"[Freeplay] Board build ahead failed: {e}"); }
            if (IsInsideTree() && ReferenceEquals(Session.Progress.Run, run)) Guard(() => OpenFight(setup));
        });
    }
    private void OpenFight(CombatSetup setup)
    {
        _assembly.SetActive(false); _ui.Visible = false; _combat!.SetPresentationVisible(true); _combat.StartEncounter(setup);
        SetPauseAbandon(true);
    }
    public void ContinueCombat() => Guard(() =>
    {
        if (!_combatFinished || Session.Run.PendingOutcome is not { } won) return;
        _combat!.EndHostedEncounter();
        Session.ResolveCombat(won);
        Session.Run.PendingOutcome = null; _combatFinished = false; Save(); ShowRun();
    });
    public override void _ExitTree()
    {
        Ungilded.Dev.DevJumpMenu.Instance?.UnbindFreeplay(this);
        SetPauseAbandon(false);
        // Fights resume from their entry checkpoint; never save half a turn or a different draft.
        if (_loaded && (_combat == null || _ui.Visible || _combatFinished))
        {
            try { Save(); } catch (Exception e) { GD.PushError($"[Freeplay] Save failed: {e.Message}"); }
        }
        Session?.Dispose();
    }
}
