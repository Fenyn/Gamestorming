using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Knowledge;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>
/// The live forecast card. The harness fight runs with an empty journal. Each case aims an action through the
/// live controller, hovers its target and checks the card the decision slot draws: the headline chance against
/// Core's own preview, bands that add to 100, the Sneak gate product, the per-degree effects, the HP ghosts on
/// the target card and the token's world bar, the "Details" key hint, the row hover and the held details panel
/// (on screen, clear of the acting hero, the target, the cards and the timeline) and a card whose top edge stays
/// put. Cases: masked Strike, Strike, Strike with MAP and cover, Trip, Fear, Underhanded Assault, a bomb, a spell
/// attack, a heal on the ally and an area spell. Rendered with UNGILDED_SHOT_DIRECTORY set, it also saves each
/// case at rest, with the row hover, the result hover and the details panel, plus the Strike at 1600x900.
/// </summary>
public partial class ForecastSpike : SpikeBase
{
    [Export] public PackedScene? CombatScene { get; set; }
    [Export(PropertyHint.Range, "1,10,1")] public int StartLevel { get; set; } = 2;
    [Export] public int MapSeed { get; set; } = 20260804;
    [Export] public int CombatSeed { get; set; } = 1337;
    [Export] public float TurnWaitSeconds { get; set; } = 60f;
    [Export] public float PollSeconds { get; set; } = 0.1f;
    [Export] public float SettleSeconds { get; set; } = 1.5f;
    [Export] public float PopupSettleSeconds { get; set; } = 0.4f;
    [Export] public float MinGap { get; set; } = 12f;
    [Export] public int CropMargin { get; set; } = 24;
    [Export] public int CropScale { get; set; } = 2;
    [Export] public Vector2I SmallWindow { get; set; } = new(1600, 900);

    /// <summary>The label the bottom hint row gives the held details key.</summary>
    [Export] public string DetailsHint { get; set; } = "Details";

    private string _directory = "";
    private Forecast? _lastForecast;
    private Rect2? _cardHome;
    private readonly List<string> _counts = new();

    private bool Capturing => !Headless && _directory.Length > 0;

    protected override string Banner => "==================== FORECAST SPIKE ====================";

    protected override async Task RunSpikeAsync(DataManager data)
    {
        _directory = OS.GetEnvironment("UNGILDED_SHOT_DIRECTORY");
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);
        if (CombatScene == null) { AbortFail("[Forecast] CombatScene must be set."); return; }
        if (Capturing) DirAccess.MakeDirRecursiveAbsolute(_directory);
        Check("the forecast_details action is in the input map", InputMap.HasAction(InputNames.ForecastDetails));

        var setup = HarnessEncounter.Build(data, StartLevel, true, HarnessEncounter.SewerBiome, MapSeed, CombatSeed);
        Check("the harness encounter builds", setup != null);
        if (setup == null) return;
        var scene = CombatScene.Instantiate<CombatScene>();
        AddChild(scene);
        scene.Journal = new MonsterJournal();
        scene.StartEncounter(setup);
        var session = scene.Session;
        Check("the encounter started a session", session != null);
        if (session == null) return;
        await WaitFor(() => scene.IsPlayerTurn);
        Check("a hero turn arrived", scene.IsPlayerTurn);
        if (!scene.IsPlayerTurn) return;
        var hero = session.CurrentActor!;
        scene.SkipIntro();
        await WaitFor(() => ReferenceEquals(scene.Controller?.ActingCreature, hero) && scene.Controller?.Busy == false);
        scene.Controller!.AttackPreviewChanged += preview => _lastForecast = preview;

        var ally = session.Team1.FirstOrDefault(c => !ReferenceEquals(c, hero) && c.Health?.IsAlive == true);
        var rat = session.Team2.FirstOrDefault(r => r.Health?.IsAlive == true);
        Check("a second hero and a rat are on the board", ally != null && rat != null);
        if (ally == null || rat == null) return;
        var homes = new[] { hero, ally, rat }.ToDictionary(c => c, c => c.GridPosition);
        var exec = session.PlayerActions;
        try
        {
            Check("the hero can stand next to the rat", exec.Query(() => ForecastHarness.PlaceForStrike(scene, hero, ally, rat)));
            await StrikeCase(scene, hero, rat, "4_masked_strike", masked: true);
            ForecastHarness.RevealAll(scene.Journal, rat);
            await StrikeCase(scene, hero, rat, "1_strike", masked: false);
            if (Capturing) await AtSmallWindow(() => StrikeCase(scene, hero, rat, "1_strike_1600", masked: false));
            await MapCoverCase(scene, hero, rat);
            await TripCase(scene, hero, rat);
            await FearCase(scene, (PF2eCharacter)hero, rat);
            await BombCase(scene, hero, rat);
            await SpellAttackCase(scene, (PF2eCharacter)hero, rat);
            await HealCase(scene, (PF2eCharacter)hero, ally);
            await AreaCase(scene, (PF2eCharacter)hero, rat);
            await UnderhandedCase(scene, hero, ally, rat);
        }
        finally
        {
            exec.Run(() =>
            {
                foreach (var (unit, home) in homes)
                    if (unit.GridPosition != home && session.Grid.GetGroundOccupant(home) == null) session.Grid.MoveCreature(unit, home);
            });
        }
        foreach (var line in _counts) GD.Print($"[Forecast] {line}");
        scene.EndHostedEncounter();
    }

    private async Task AtSmallWindow(Func<Task> run)
    {
        var window = GetWindow();
        var size = window.Size;
        var home = _cardHome;
        _cardHome = null;
        window.Size = SmallWindow;
        await WaitSeconds(SettleSeconds);
        try { await run(); }
        finally
        {
            window.Size = size;
            _cardHome = home;
            await WaitSeconds(SettleSeconds);
        }
    }

    private async Task WaitFor(Func<bool> done)
    {
        for (float waited = 0; !done() && waited < TurnWaitSeconds; waited += PollSeconds)
            await WaitSeconds(PollSeconds);
    }

    /// <summary>Aim through <paramref name="begin"/>, hover <paramref name="target"/> and return the forecast the
    /// controller sent the card.</summary>
    private async Task<Forecast?> Aim(CombatScene scene, ICharacter actor, ICharacter target, Action begin)
    {
        // A hover focus marks the camera as user-panned, which makes the rig skip the action framing; a turn-start
        // focus on the target clears that, so the target and its world HP bar are on screen.
        if (Rig(scene.ActiveCamera) is { } rig && scene.UnitVisual(target) is { } token)
            rig.FocusOn(token.GlobalPosition, 0f, turnStart: true);
        await WaitSeconds(PollSeconds);
        scene.FrameTiles(actor.GridPosition, target.GridPosition);
        _lastForecast = null;
        begin();
        await WaitSeconds(PollSeconds);
        scene.HoverTile(target.GridPosition);
        await WaitSeconds(PollSeconds);
        return _lastForecast;
    }

    private static OrbitCameraRig? Rig(Node node)
    {
        for (var at = node.GetParent(); at != null; at = at.GetParent())
            if (at is OrbitCameraRig rig) return rig;
        return null;
    }

    private async Task EndAim(CombatScene scene)
    {
        scene.Controller!.Cancel();
        scene.ClearHover();
        scene.RestoreCamera();
        await WaitFor(() => !scene.Controller.Busy);
    }

    /// <summary>Every roll's bands add to 100, and the card draws what the controller sent.</summary>
    private void CheckCard(CombatScene scene, string id, Forecast forecast)
    {
        var card = scene.CommandBar.Decision.Forecast;
        Check($"{id}: the card shows the forecast ({ForecastProbe.Describe(forecast)})",
            card.IsVisibleInTree() && ReferenceEquals(card.Shown, forecast));
        Check($"{id}: the header names the action and the target ({card.HeaderText})",
            card.HeaderText.StartsWith(forecast.Action) && card.HeaderText.Contains(forecast.Target));
        foreach (var roll in forecast.Rolls)
            if (roll.Bands is { } b)
                Check($"{id}: {roll.Label} bands add to 100 ({b.CritFailure}/{b.Failure}/{b.Success}/{b.CritSuccess})",
                    Mathf.Abs(b.Total - 100f) < 0.01f);
        Check($"{id}: the bottom hints offer {DetailsHint} ({string.Join(", ", scene.CommandHints)})",
            scene.CommandHints.Contains(DetailsHint));
        if (forecast.Hp is { } hp)
        {
            Check($"{id}: the target's world HP bar shows the ghost", scene.Forecasts.GhostPlate?.GhostShown == true);
            var panel = hp.TargetId == scene.Session!.CurrentActor?.UniqueId ? scene.InspectPanel : scene.TargetCard;
            Check($"{id}: the card that shows the target draws the ghost on its HP bar",
                !panel.IsVisibleInTree() || panel.HpGhost.Shown);
        }
        _counts.Add($"{id}: {card.RestText().Count()} text items at rest [{string.Join(" | ", card.RestText())}]");
    }
}
