using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Data;
using Ungilded.Terrain;
using Ungilded.UI;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// Node3D root that assembles a 2.5D tactical combat. It composes child components and routes
/// between them: <see cref="EncounterOwner"/> owns the session and its loop,
/// <see cref="CombatBoard"/> the surface and the unit tokens, <see cref="HudProjector"/> and its
/// parts the HUD, <see cref="TargetingPresenter"/> the aiming feedback and
/// <see cref="TutorialBridge"/> the tutorial hooks. All rules live in the plain-C# session and
/// controller. Its public members are the facade hosts and spikes call.
/// </summary>
public partial class CombatScene : Node3D
{
    [Export] public bool EncounterIntroEnabled { get; set; } = true;
    [Export] public Ungilded.Fx.SpellVfxLibrary? SpellEffects { get; set; }
    /// <summary>False when the host shows its own defeat screen (the run end).</summary>
    [Export] public bool DefeatBannerEnabled { get; set; } = true;
    [Export(PropertyHint.Range, "0,2,0.05")] public float AiActionDelaySeconds { get; set; } = 0.6f;
    /// <summary>How long a turn stays current after its creature died mid-turn (a Reactive Strike
    /// kill during its Stride), before the turn ends and the next combatant starts.</summary>
    [Export(PropertyHint.Range, "0,2,0.05")] public float RemovedTurnBeatSeconds { get; set; } = 0.5f;

    /// <summary>Multipliers on the presentation's timing for each Combat speed option: the beats between
    /// board events, the AI's pause before each action, the dice beats, the damage numbers, the hit,
    /// dodge and death juice and the HP bar's slide. 1 is the original pace; 1.25 plays them a quarter
    /// slower. Walking, swing clips and the camera keep their own speed.</summary>
    [Export(PropertyHint.Range, "0.5,2,0.05")] public float SlowPace { get; set; } = 1.5f;

    [Export(PropertyHint.Range, "0.5,2,0.05")] public float NormalPace { get; set; } = 1.25f;
    [Export(PropertyHint.Range, "0.5,2,0.05")] public float FastPace { get; set; } = 1f;

    /// <summary>The pace the player's Combat speed option picks.</summary>
    public float PresentationPace => Ungilded.Settings.UserSettings.CombatSpeed switch
    {
        Ungilded.Settings.CombatSpeed.Slow => SlowPace,
        Ungilded.Settings.CombatSpeed.Fast => FastPace,
        _ => NormalPace,
    };

    private GridOverlay3D _overlay = null!;
    private MoveBandOverlay3D _moveBands = null!;
    private Node3D _unitLayer = null!;
    private Node3D _popupLayer = null!;
    private GridInput3D _input = null!;
    private OrbitCameraRig _cameraRig = null!;
    private CanvasLayer _hud = null!;
    private CanvasLayer _introLayer = null!;
    private HudRoot _tacticalHud = null!;

    /// <summary>The ground under the fight: terrain view, backdrop and placeholder floor.</summary>
    private TerrainStage _terrain = null!;
    public Camera3D ActiveCamera => _cameraRig.Camera;

    private DiceRollPanel _dice = null!;
    private ActionBar _actionBar = null!;
    private CombatLogPanel _log = null!;
    private TurnOrderBar _turnBar = null!;
    private VictoryBanner _victoryBanner = null!;
    private ReactionPromptPanel _reactionPrompt = null!;
    private UnitInspectPanel _inspectPanel = null!;

    // Components are exports, not %-names: hosts set facade members on a fresh instance before
    // _Ready, and exported node references resolve when the scene is instantiated.
    [Export] private EncounterOwner _encounter = null!;
    [Export] private CombatBoard _board = null!;
    [Export] private HudSelection _selection = null!;
    [Export] private HudProjector _projector = null!;
    [Export] private UnitCardProjector _cards = null!;
    [Export] private BoardPlates _plates = null!;
    [Export] private TurnStripProjector _strip = null!;
    [Export] private HiddenAbilityPulse _hidden = null!;
    [Export] private TargetingPresenter _targeting = null!;
    [Export] private TutorialBridge _tutorial = null!;
    [Export] private TutorialFocusResolver _focus = null!;
    [Export] private HudGeometry _geometry = null!;
    [Export] private ReactionPromptPlacement _placement = null!;

    private GodotPresenter3D _presenter = null!;
    private CombatLogBridge? _logBridge;

    /// <summary>
    /// True once the persistent scene nodes (input, action bar) are subscribed. Those nodes outlive
    /// every encounter, so their handlers are wired exactly once — a second StartEncounter would
    /// otherwise stack a duplicate handler per encounter. Handlers that hang off the per-encounter
    /// session / controller are wired again each time, because those objects are new.
    /// </summary>
    private bool _viewWired;

    /// <summary>
    /// Raised once when the encounter result is known (relays the session's EncounterFinished).
    /// No subscriber in the combat proof; a future meta-layer host scores the result from here.
    /// </summary>
    public event System.Action<PF2e.Core.BattleResult>? EncounterFinished;

    public override void _Ready()
    {
        _overlay = GetNode<GridOverlay3D>("%GridOverlay");
        _moveBands = GetNode<MoveBandOverlay3D>("%MoveBands");
        _unitLayer = GetNode<Node3D>("%UnitLayer");
        _popupLayer = GetNode<Node3D>("%PopupLayer");
        _input = GetNode<GridInput3D>("%GridInput");
        _cameraRig = GetNode<OrbitCameraRig>("%CameraRig");
        _terrain = GetNode<TerrainStage>("%TerrainStage");
        _hud = GetNode<CanvasLayer>("%HUD");
        _introLayer = GetNode<CanvasLayer>("%IntroLayer");
        _tacticalHud = GetNode<HudRoot>("%HudRoot");

        _turnBar = GetNode<TurnOrderBar>("%TurnOrderBar");
        _log = GetNode<CombatLogPanel>("%CombatLog");
        _dice = GetNode<DiceRollPanel>("%DiceRoll");
        ApplyUserSettings();
        Ungilded.Settings.UserSettings.Changed += ApplyUserSettings;
        _actionBar = GetNode<ActionBar>("%ActionBar");
        _victoryBanner = GetNode<VictoryBanner>("%VictoryBanner");
        _victoryBanner.Continued += () => ResultsContinued?.Invoke();
        _reactionPrompt = GetNode<ReactionPromptPanel>("%ReactionPrompt");
        _inspectPanel = GetNode<UnitInspectPanel>("%UnitInspect");
        BuildJournal();
        BuildHeroFaces();
        WireComponents();
        // Modal blocking needs no wiring here: the reaction prompt pushes HudRoot's modal state
        // and the action bar's hotkeys query it directly through their shared parent.
    }

    /// <summary>
    /// Entry point: hand an assembled encounter and it plays out. Callable again on the same scene —
    /// the roguelite loop runs encounter after encounter through one CombatScene — because
    /// <see cref="ResetEncounter"/> drops everything the previous encounter owned first.
    /// </summary>
    public void StartEncounter(CombatSetup setup, TerrainHeightMap? borrowedHeights = null)
    {
        var outgoingCamera = GetViewport().GetCamera3D();
        Transform3D? outgoingPose = outgoingCamera != _cameraRig.Camera || _session != null
            ? outgoingCamera?.GlobalTransform : null;
        float outgoingFov = outgoingCamera?.Fov ?? _cameraRig.Camera.Fov;
        ResetEncounter(setup);
        _board.Borrow(borrowedHeights);
        ProcessMode = ProcessModeEnum.Inherit;
        _cameraRig.Camera.Current = true;

        var session = _encounter.Begin(setup, setup.NoRecallKnowledge ? null : Journal, Tutorial);
        session.Run(() => PresentEncounter(session, setup, borrowedHeights, outgoingPose, outgoingFov));
    }

    /// <summary>Build the board, the HUD and the presenter for a session that just set up, then start its loop.</summary>
    private void PresentEncounter(CombatSession session, CombatSetup setup, TerrainHeightMap? borrowedHeights,
        Transform3D? outgoingPose, float outgoingFov)
    {
        // The sprites load on worker threads while the board builds.
        foreach (var unit in session.Team1.Concat(session.Team2))
        {
            EnemySpriteMap.Request(CombatBoard.EnemyFolderFor(session, unit) ?? HeroSpriteMap.FolderFor(unit.Id));
            foreach (var shape in ShapeArt.FoldersFor(unit)) EnemySpriteMap.Request(shape);
        }
        ShapeArt.Register();
        var controller = _encounter.Controller!;
        session.PlayerActions.ForcedMovementDestinationChooser = controller.RequestFeatDestination;
        session.PlayerActions.FighterFeatTargetChooser = controller.RequestFeatTarget;
        ApplyHostControls();
        ApplyAutoReactions();

        // A restart reuses this scene, so the previous encounter's history must not bleed through.
        _log.ClearLog();

        // Board surface first: everything below is positioned against it.
        _terrain.Visible = borrowedHeights == null;
        if (borrowedHeights == null) BuildBoard(setup);
        else _terrain.SetLookActive(false);
        var heights = _board.Heights;

        // The HD-2D effects load here, as the board builds, and not in the frame of the first hit.
        Ungilded.Fx.FxLibrary.PreloadEncounterEffects();
        _presenter = new GodotPresenter3D(_popupLayer, heights) { Pace = PresentationPace, StepSound = setup.BiomeId is { } biome && Ungilded.World.OpenAir.Is(biome) ? "step_grass" : "step_stone" };
        _presenter.HpShown += _projector.HpShown;
        _presenter.SpellEffectPlayed += GodotPresenter3D.SoundEffect;
        Audio.SoundBoard.Instance?.EnterFight(setup.Music);
        // Crits and deaths kick the camera through the rig's shake seam (rig > ShakePivot > Camera3D);
        // turn starts and walks move the rig itself through its focus seam.
        _presenter.Shake = _cameraRig.Shake;
        _presenter.Focus = _cameraRig;
        _presenter.Cutaway = borrowedHeights == null ? _terrain.Cutaway : null;
        WatchFallen(setup);
        WatchRolls(session);
        _strip.Presenter = _presenter;
        _overlay.SetHeightMap(heights, _presenter.Cutaway);
        _moveBands.SetHeightMap(heights);
        ShowSpellZones(session, heights);
        ShowHazards(setup, heights);
        WatchGroundItems(session.Runtime, heights);

        _cameraRig.FrameBoard(GridSpace.BoardCenter(setup.GridWidth, setup.GridHeight, heights),
            setup.GridWidth, setup.GridHeight);
        _cameraRig.KeepSharp = setup.KeepsBoardClear ? heights.StandingBox(setup.GridWidth, setup.GridHeight) : null;
        SpawnUnits();
        _presenter.WatchSpellEffects(session.Runtime!.Events, SpellEffects);
        Ungilded.Fx.ThreeMarks.Watch(_popupLayer, () => _board.Units.Values, heights, setup.Layout, setup.GridWidth, setup.GridHeight, session);
        _ = Ungilded.Fx.SpellVfxWarmup.PrepareOverFrames(this, SpellEffects, session.Team1.Concat(session.Team2));
        InstallRuleViews(session, heights);
        InstallLighting(setup, borrowedHeights == null);
        GetNode<FighterPop>("%FighterPop").Show(true);
        NoteIntroFoes();
        NoteEncountered();

        var logBridge = new CombatLogBridge(_log, session.Runtime!.Events, session.Knowledge, session.Team1, session.Team2,
            () => session.RoundNumber,
            unit => UnitPortraits.For(unit.CreatureStats == null ? unit.Id : "", CombatBoard.EnemyFolderFor(session, unit) ?? ""));
        logBridge.AttackTargetNamed += _projector.NoteBoardTarget;
        logBridge.SpellRolled += _rolls!.NoteSpell;
        logBridge.SpellHealed += _rolls.NoteHeal;
        logBridge.OwnerOf = _rolls.OwnerOf;
        logBridge.BoardMoment = () => _presenter.BoardMoment;
        _logBridge = logBridge;
        var presenter = _presenter;
        var tree = GetTree();
        session.SetPresenter(evt => PresentAsync(evt, session, presenter, logBridge, tree));
        _hidden.Watch();
        // Interactive reaction prompts: the session suspends combat on this Task until the modal
        // panel resolves (works mid-enemy-turn too — the enemy's strike awaits it). The roll that
        // raised the prompt plays the full beat.
        session.ReactionPromptHandler = async view =>
        {
            if (_rolls is { } rolls) await rolls.BeforePrompt();
            bool use;
            try { use = await _projector.ShowReactionPrompt(view); }
            finally { _rolls?.AfterPrompt(); }
            if (use) _beforePlayerCommand?.Invoke(new PlayerOrder(PlayerOrderKind.Reaction, CombatantById(view.SourceId)));
            return use;
        };
        session.RemovedTurnBeat = () => PausableDelay.Wait(tree, RemovedTurnBeatSeconds * PresentationPace, presenter.CancellationToken);
        _input.Setup(_cameraRig.Camera, setup.GridWidth, setup.GridHeight, heights, _presenter.Cutaway);
        // One click-vs-drag threshold for the whole gesture: the rig's value wins.
        _input.DragThresholdPixels = _cameraRig.DragThresholdPixels;

        // Per-encounter objects: wire every time.
        WireControllerToView();
        WireSession();
        _tutorial.Bind(session, controller);
        RefreshControlLock();
        // Persistent scene nodes: wire once (see _viewWired). Their handlers read the CURRENT
        // controller / session, so they stay correct across encounters.
        if (!_viewWired)
        {
            _viewWired = true;
            WireInput();
            WireActionBar();
        }

        RefreshTurnOrder();
        _actionBar.SetInteractable(false);

        _presenter.CancellationToken = _encounter.Token;
        controller.CancellationToken = _encounter.Token;
        _encounter.Run(token => RunIntroAndEncounter(session, setup, outgoingPose, outgoingFov, token));
    }

    /// <summary>Pace, log, frame and play one battle event, then bring the HUD up to date.</summary>
    private async Task PresentAsync(BattleEvent evt, CombatSession session, GodotPresenter3D presenter,
        CombatLogBridge logBridge, SceneTree tree)
    {
        await presenter.BoardSettled(evt);
        var pause = Task.CompletedTask;
        if (evt.Source != null)
        {
            SummonArt.RequestFor(evt, picked: session.IsPlayerControlled(evt.Source));
            pause = AiActionPacing.Wait(tree, evt, session.IsPlayerControlled(evt.Source), AiActionDelaySeconds * PresentationPace, presenter.CancellationToken);
        }
        if (_rolls is { } rolls) await rolls.Before(evt);
        if (_studies is { } studies) await studies.Before(evt, presenter.CancellationToken);
        await pause;
        logBridge.Present(evt);
        if (evt.Type is BattleEventType.AttackRolled or BattleEventType.SpellCast
            && evt.Source != null && evt.Target != null)
        {
            _projector.NoteBoardTarget(evt.Target);
            var heights = _board.Heights;
            _cameraRig.FrameAction(GridSpace.CreatureToWorld(evt.Source.GridPosition, evt.Source.TileWidth, heights),
                GridSpace.CreatureToWorld(evt.Target.GridPosition, evt.Target.TileWidth, heights));
        }
        _hidden.BeforePresented(evt);
        await presenter.Present(evt);
        _projector.Presented(evt);
        if (_rolls is { } played) await played.After(evt);
        if (_studies is { } studied) await studied.Settle(presenter.CancellationToken);
        if (evt.Type is BattleEventType.DamageDealt or BattleEventType.Healed
            or BattleEventType.CreatureDied
            || evt.Type == BattleEventType.AttackRolled && evt.Degree < PF2e.Data.DegreeOfSuccess.Success)
            _cameraRig.RestorePlanningView();
        _cards.Refresh();
    }

    /// <summary>The options apply at once, mid-fight included.</summary>
    private void ApplyUserSettings()
    {
        _dice.AnimationsEnabled = Ungilded.Settings.UserSettings.DiceReveal;
        float pace = PresentationPace;
        _dice.Pace = pace;
        if (_presenter != null) _presenter.Pace = pace;
        foreach (var unit in _board.Units.Values) unit.ApplyPace(pace);
        ApplyOrderSettings();
    }

    public override void _Process(double delta) => InEncounter(() =>
    {
        _session?.ReconcileOccupancy();
        if (_session != null && _terrain.Cutaway is { } cutaway)
        {
            _standing.Clear();
            AddStanding(_session.Team1);
            AddStanding(_session.Team2);
            cutaway.SetOccupied(_standing);
            // The open room follows the tokens themselves, so a hole in a pillar glides with its unit.
            if (cutaway.OpenRoom) cutaway.SetFigures(_board.Units.Values.Where(u => u.IsVisibleInTree()).Select(u => u.GlobalPosition));
        }
        if (_session != null && _terrain.CutsTrees) _terrain.SetTreeFigures(_board.Units.Values.Where(u => u.IsVisibleInTree()).Select(u => u.GlobalPosition));
        _rolls?.Tick(delta);
        foreach (var unit in _board.Units.Values)
        {
            unit.RefreshHold();
            unit.ShowStone(_strip.ShowsPetrified(unit.Character));
        }
        _strip.Tick(delta);
        _cards.ClearRollPanel();
        if (_session != null) _plates.Layout();
        _placement.Layout();
    });

    /// <summary>The tiles living creatures stand on, refilled every frame.</summary>
    private readonly List<(int X, int Y)> _standing = new();

    private void AddStanding(IEnumerable<ICharacter> team)
    {
        foreach (var unit in team)
        {
            if (unit.Health is { IsDead: true }) continue;
            for (int x = 0; x < unit.TileWidth; x++)
                for (int y = 0; y < unit.TileWidth; y++)
                    _standing.Add((unit.GridPosition.x + x, unit.GridPosition.y + y));
        }
    }

    private void SpawnUnits()
    {
        foreach (var unit in _session.Team1) AddUnitVisual(unit);
        foreach (var unit in _session.Team2) AddUnitVisual(unit);
    }

    /// <summary>The unit's token on the board, or null for one without a token.</summary>
    public UnitVisual3D? UnitVisual(ICharacter character) => _board.Units.For(character);

    private void AddUnitVisual(ICharacter character)
    {
        var visual = _board.Spawn(_session, character, PresentationPace);
        _presenter.RegisterUnit(character, visual);
        _strip.Track(character);
        visual.ShapeShown += _cards.Refresh;
        visual.ShowsCondition = condition => _strip.Shows(character, condition);
    }
}
