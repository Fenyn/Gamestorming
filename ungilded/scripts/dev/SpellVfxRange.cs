using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Fx;

namespace Ungilded.Dev;

/// <summary>Interactive real-combat spell range with a repeatable rendered command-path check.</summary>
public partial class SpellVfxRange : Node
{
    [Export] public PackedScene CombatScene { get; set; } = null!;
    [Export] public Button RefillButton { get; set; } = null!;
    [Export] public Button ResetButton { get; set; } = null!;
    [Export] public Label Status { get; set; } = null!;
    [Export(PropertyHint.Dir)] public string ShotPath { get; set; } = "";
    [Export] public Vector3 CaptureEye { get; set; }
    [Export] public Vector3 CaptureLookAt { get; set; }
    [Export] public float CaptureFov { get; set; }
    [Export] public PackedScene OccluderScene { get; set; } = null!;
    [Export] public PackedScene? LitLook { get; set; }
    [Export] public Material? LitFloor { get; set; }
    private CombatScene? _combat;
    private int _failures;
    private Vector3 _lastImpact;
    private Vector3 _lastGround;

    public override void _Ready()
    {
        if (OS.GetCmdlineUserArgs().Contains("--rank1-vfx-test")) ShotPath = ShotPath.PathJoin("rank1");
        if (OS.GetCmdlineUserArgs().Contains("--layered-vfx-test"))
            ShotPath = ShotPath.PathJoin(OS.GetCmdlineUserArgs().Contains("--before") ? "layered_before" : "layered");
        if (OS.GetCmdlineUserArgs().Contains("--occlusion-vfx-test"))
            ShotPath = ShotPath.PathJoin(OS.GetCmdlineUserArgs().Contains("--before") ? "occlusion_before" : "occlusion");
        if (CoverageGroup(OS.GetCmdlineUserArgs()) is { } group)
        {
            _ = CoverageCases(group);
            ShotPath = ShotPath.PathJoin("coverage").PathJoin(group);
        }
        if (OS.GetCmdlineUserArgs().Contains("--side")) ShotPath = ShotPath.PathJoin("side");
        if (OS.GetCmdlineUserArgs().Contains("--lit")) ShotPath = ShotPath.PathJoin("lit");
        RefillButton.Pressed += Refill;
        ResetButton.Pressed += () => { RepeatButton.ButtonPressed = false; Start(); };
        Start();
        SetupControls();
        if (OS.GetCmdlineUserArgs().Contains("--hd-vfx-test"))
        {
            GetWindow().SetFlag(Window.Flags.NoFocus, true);
            _ = RunHdChecks();
        }
        if (OS.GetCmdlineUserArgs().Contains("--range-camera-test"))
        {
            GetWindow().SetFlag(Window.Flags.NoFocus, true);
            _ = RunCameraChecks();
        }
        if (OS.GetCmdlineUserArgs().Contains("--auto-target-test"))
        {
            GetWindow().SetFlag(Window.Flags.NoFocus, true);
            _ = RunAutoTargetChecks();
        }
        if (OS.GetCmdlineUserArgs().Any(arg => arg is "--spell-vfx-test" or "--rank1-vfx-test" or "--layered-vfx-test" or "--occlusion-vfx-test"))
        {
            GetWindow().SetFlag(Window.Flags.NoFocus, true);
            _ = RunChecks();
        }
    }

    private void Start(string first = "fenwick")
    {
        ReleaseCaptureCamera();
        if (_combat != null) { _combat.EndHostedEncounter(); RemoveChild(_combat); _combat.QueueFree(); }
        _combat = CombatScene.Instantiate<CombatScene>();
        _combat.EncounterIntroEnabled = false; _combat.ResultBannerEnabled = false; _combat.AutoEndTurn = false;
        if (OS.GetCmdlineUserArgs().Contains("--lit"))
        {
            var stage = _combat.GetNode<Ungilded.Terrain.TerrainStage>("%TerrainStage");
            stage.DefaultLook = LitLook;
            stage.GetNode<MeshInstance3D>(stage.PlaceholderFloorPath).MaterialOverride = LitFloor;
        }
        if (OS.GetCmdlineUserArgs().Contains("--day"))
        {
            var stage = _combat.GetNode<Ungilded.Terrain.TerrainStage>("%TerrainStage");
            stage.DefaultLook = GD.Load<PackedScene>("res://scenes/looks/forest.tscn");
            stage.GetNode<MeshInstance3D>(stage.PlaceholderFloorPath).MaterialOverride =
                new StandardMaterial3D { AlbedoColor = new Color(0.78f, 0.74f, 0.62f), Roughness = 0.9f };
        }
        else if (Hd && !OS.GetCmdlineUserArgs().Contains("--lit"))
        {
            var stage = _combat.GetNode<Ungilded.Terrain.TerrainStage>("%TerrainStage");
            stage.GetNode<MeshInstance3D>(stage.PlaceholderFloorPath).MaterialOverride = new StandardMaterial3D
            {
                AlbedoTexture = GD.Load<Texture2D>("res://assets/textures/terrain/sewer/floor_a.png"),
                TextureFilter = BaseMaterial3D.TextureFilterEnum.Nearest,
                Uv1Triplanar = true, Uv1WorldTriplanar = true, Uv1Scale = Vector3.One * 0.5f, Roughness = 0.85f,
            };
        }
        AddChild(_combat);
        _combat.StartEncounter(Option("reel") != null ? ReelSetup(DataManager.Instance!) : GroundFrom(BuildSetup(DataManager.Instance!, first), DataManager.Instance!));
        if (AutoMode)
        {
            // Reclaim the viewport synchronously, before a rebuilt encounter can render its camera.
            BeginCaptureCamera();
            _combat.GetNode<CanvasLayer>("%HUD").Hide();
            _combat.GetNode<GridInput3D>("%GridInput").ProcessMode = ProcessModeEnum.Disabled;
        }
        if (OS.GetCmdlineUserArgs().Any(arg => arg is "--layered-vfx-test" or "--occlusion-vfx-test" or "--hd-vfx-test"))
            _combat.GetNode<GridInput3D>("%GridInput").ProcessMode = ProcessModeEnum.Disabled;
        Status.Text = $"{SpellVfxCatalog.SpellIds.Count()} spells / 4 traditions";
    }

    private void Check(string label, bool pass)
    {
        GD.Print($"  [{(pass ? "PASS" : "FAIL")}] {label}");
        if (!pass) _failures++;
    }

    private async Task RunChecks()
    {
        try
        {
            var args = OS.GetCmdlineUserArgs();
            bool rankOne = args.Contains("--rank1-vfx-test");
            bool occlusion = args.Contains("--occlusion-vfx-test");
            bool layered = args.Contains("--layered-vfx-test") || occlusion;
            var cases = occlusion ? OcclusionCases : layered ? LayeredCases : rankOne ? RankOneCases : new[] { ("ignition", "fenwick", -1), ("electric-arc", "fenwick", -1),
                ("force-barrage", "fenwick", 0), ("grease", "fenwick", 0), ("heal", "tharr", 1),
                ("shield", "fenwick", -1), ("guidance", "tharr", -1), ("fear", "flick", -1),
                ("frostbite", "fenwick", -1), ("caustic-blast", "fenwick", -1), ("divine-lance", "tharr", -1),
                ("void-warp", "flick", -1), ("slashing-gust", "grub", -1), ("tangle-vine", "fenwick", -1),
                ("spout", "grub", -1), ("scatter-scree", "fenwick", -1), ("haunting-hymn", "flick", -1) };
            if (args.Contains("--study")) cases = cases.Where(item => item.Item1 is "electric-arc" or "void-warp" or "ignition").ToArray();
            if (CoverageGroup(args) is { } group) cases = CoverageCases(group);
            string? filter = CaptureFilter(args);
            if (filter != null && !cases.Any(item => item.Item1 == filter))
                throw new ArgumentException("No capture case for spell: " + filter);
            foreach (var (id, hero, variant) in cases.Where(item => filter == null || item.Item1 == filter))
            {
                Start(hero);
                for (int frame = 0; frame < 300 && !_combat!.IsPlayerTurn; frame++)
                    await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                if (layered) await ToSignal(GetTree().CreateTimer(0.8), SceneTreeTimer.SignalName.Timeout);
                var session = _combat!.Session!;
                session.ReactionPromptHandler = view => { view.Choice.Index = 0; return Task.FromResult(true); };
                var caster = _casters.First(c => c.Id == hero);
                var spell = RangeSpell(id);
                string castId = spell.SpellId;
                var target = AllyCasts.Contains(id) ? _casters.First(c => c.Id != hero)
                    : occlusion ? session.Team2.Last() : session.Team2.First();
                var played = 0;
                var links = new List<(Vector3 Start, Vector3 EndOffset, float Delay)>();
                var stockPositions = new List<Vector3>();
                var legacyPositions = new List<Vector3>();
                var popup = _combat.GetNode<Node3D>("%PopupLayer");
                void Watch(Node node)
                {
                    if (node is SpellLinkFx link) links.Add((link.Position, link.EndOffset, link.PlaybackDelay));
                    if (node is StockSpellFx fx && fx.SpellId == castId)
                    {
                        played++; stockPositions.Add(fx.Position);
                        _lastImpact = fx.Position; _lastGround = fx.GroundPosition;
                        uint seed = 4100;
                        foreach (var path in fx.Emitters.Concat(fx.TimelineEmitters))
                        {
                            var emitter = fx.GetNode<GpuParticles3D>(path);
                            emitter.UseFixedSeed = true; emitter.Seed = seed++;
                        }
                    }
                    if (node is HitSpark or AcidSplash or TreatWounds)
                        legacyPositions.Add(((Node3D)node).Position);
                    if (filter != null && node is OneShotFx effect)
                        GD.Print($"  VFX TRACE {effect.GetType().Name} at {effect.Position}");
                }
                if (filter != null)
                {
                    session.Runtime!.Events.OnOutcome += outcome =>
                    {
                        if (outcome is HealingOutcome or DamageOutcome)
                            GD.Print($"  VFX TRACE {outcome.GetType().Name} {outcome.Source?.Name} -> {outcome.Target?.Name}, action {outcome.Action}");
                    };
                }
                popup.ChildEnteredTree += Watch;
                using (var entered = session.Runtime!.Enter())
                {
                    session.Runtime.Random.ClearAllOverrides();
                    int d20 = spell.Spell.DefenseType == PF2e.Data.SpellDefenseType.SpellAttack ? 20 : 1;
                    for (int roll = 0; roll < 16; roll++) session.Runtime.Random.EnqueueD20(d20);
                }
                var aim = SelfCasts.Contains(id) ? caster.GridPosition : target.GridPosition;
                if (layered && !DisplayServer.GetName().Equals("headless")) BeginCaptureCamera();
                if (occlusion && args.Contains("--wall"))
                {
                    var wall = OccluderScene.Instantiate<Node3D>();
                    var normal = RangeCamera.GlobalBasis.Z;
                    var towardCamera = new Vector3(normal.X, 0, normal.Z).Normalized();
                    wall.Position = new Vector3(target.GridPosition.x + 0.5f, 1.2f, target.GridPosition.y + 0.5f) + towardCamera;
                    wall.Rotation = new Vector3(0, Mathf.Atan2(normal.X, normal.Z), 0);
                    _combat.AddChild(wall);
                }
                bool chain = id == "electric-arc" && args.Contains("--chain");
                bool multi = chain || id is "blazing-bolt" or "splinter-volley";
                var cast = multi ? session.PlayerActions.ExecuteCastTargets(caster, castId, variant, session.Team2.ToArray())
                    : id == "grease"
                    ? session.PlayerActions.ExecuteCastSquares(caster, castId, variant,
                        new[] { aim, aim + new PF2e.Vector2Int(1, 0), aim + new PF2e.Vector2Int(0, 1), aim + new PF2e.Vector2Int(1, 1) })
                    : session.PlayerActions.ExecuteCast(caster, castId, variant, aim);
                if (!DisplayServer.GetName().Equals("headless"))
                    await CaptureCast(cast, () => played, id, layered);
                var result = await cast;
                popup.ChildEnteredTree -= Watch;
                Check(id + " leaves the capture party alive", _casters.All(hero => hero.Health.CurrentHP > 0));
                Check(id + " resolves through the player command", result == ActionExecutionResult.Completed);
                Check(id + " plays its mapped stock effect", played > 0);
                if (multi) Check(id + " plays on both selected recipients", played == 2);
                if (SpellVfxCatalog.Find(id)?.AreaLinkFamily != null)
                {
                    Check(id + " has one continuous resolved line", links.Count == 1 && links[0].EndOffset.Length() > 1);
                    if (args.Contains("--line")) Check(id + " contacts both creatures along the line", played == 2);
                }
                if (SpellVfxCatalog.Find(id)?.LinkFamily != null)
                    Check(id + " links each impact into the cast", links.Count == played
                        && links.All(link => link.EndOffset.Length() > 0.1f
                            && stockPositions.Any(point => point.DistanceTo(link.Start + link.EndOffset) < 0.001f)));
                if (chain)
                    Check("Electric Arc impacts both recipients and chains first to second", played == 2 && links.Count == 2
                        && links[1].Start.DistanceTo(links[0].Start + links[0].EndOffset) < 0.001f
                        && links[1].Delay > links[0].Delay);
                Check(id + " avoids duplicate generic effects on its recipients", !legacyPositions.Any(legacy =>
                    stockPositions.Any(stock => new Vector2(stock.X - legacy.X, stock.Z - legacy.Z).Length() < 0.2f)));
                await ToSignal(GetTree().CreateTimer(2.2), SceneTreeTimer.SignalName.Timeout);
                Check(id + " cleans up its stock effect", !popup.GetChildren().OfType<StockSpellFx>().Any());
                Check(id + " cleans up its links", !popup.GetChildren().OfType<SpellLinkFx>().Any());
                using (var entered = session.Runtime!.Enter()) session.Runtime.Random.ClearAllOverrides();
            }
            if (args.Contains("--lifecycle")) await VerifyVfxLifecycle();
            _combat!.EndHostedEncounter();
            Check("Encounter reset releases every stock effect", !_combat.GetNode<Node3D>("%PopupLayer").GetChildren().OfType<StockSpellFx>().Any());
        }
        catch (Exception error) { GD.PushError(error.ToString()); _failures++; }
        GD.Print($"SPELL VFX RESULT: {(_failures == 0 ? "PASS" : "FAIL")} ({_failures} failures)");
        GetTree().Quit(_failures == 0 ? 0 : 1);
    }
}
