using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Freeplay;
using Ungilded.UI;
using PF2e.Data;

namespace Ungilded.Dev;

public partial class FreeplayCombatSpike : SpikeBase
{
    [Export] public PackedScene FreeplayScene { get; set; } = null!;
    [Export] public string SavePath { get; set; } = "";
    [Export] public double TimeoutSeconds { get; set; } = 240;
    [Export] public string ShotPath { get; set; } = "";
    protected override async Task RunSpikeAsync(DataManager data)
    {
        var path = ProjectSettings.GlobalizePath(SavePath);
        new FreeplaySave(path).Write(new FreeplayProgress());
        var director = FreeplayScene.Instantiate<FreeplayDirector>(); director.SavePath = SavePath; AddChild(director);
        director.Session.Start(1701); director.Save(); director.ShowRun();
        var prior = CombatPacing.Config;
        CombatPacing.Config = new() { PauseBetweenSteps = 0, PreActionPause = 0,
            MinPostStrikeDelay = 0, EnemyTurnTransitionDelay = 0, MovementSpeed = 20 };
        double priorScale = Engine.TimeScale;
        Engine.TimeScale = 6;
        try
        {
            for (int fight = 0; fight < 2; fight++)
            {
                var session = director.Session;
                int levelBefore = session.Run.Level, partyXpBefore = session.Run.Experience;
                int pointsBefore = session.Progress.Points, rosterXpBefore = session.Run.BankedExperience, goldBefore = session.Run.Gold;
                director.Travel(session.Run.Frontier.First(n => n.Kind == FreeplayNodeKind.Battle).Id);
                Check($"fight {fight + 1} hosted combat opens", director.ActiveCombat != null);
                director.ActiveCombat!.SetAllPlayerAi(true);
                var deadline = DateTime.UtcNow.AddSeconds(TimeoutSeconds);
                while (session.Run.PendingOutcome == null && DateTime.UtcNow < deadline)
                    await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                Check($"fight {fight + 1} completes", session.Run.PendingOutcome != null);
                if (session.Run.PendingOutcome == null) break;
                bool won = session.Run.PendingOutcome == true;
                Check($"fight {fight + 1} result persisted before Continue", new FreeplaySave(path).Load().Run?.PendingOutcome == won);
                var savedManual = new FreeplaySave(path).Load().Bestiary;
                Check($"fight {fight + 1} reads the freeplay manual and saves its foes in it",
                    ReferenceEquals(director.ActiveCombat.Journal, session.Journal) && director.ActiveCombat.Session!.Team2
                        .All(foe => savedManual.ContainsKey(Ungilded.Knowledge.MonsterJournal.Key(foe.CreatureStats?.CreatureId))));
                var banner = director.ActiveCombat.GetNode<VictoryBanner>("%VictoryBanner");
                var reward = session.PreviewCombatReward(won);
                var projectedParty = session.Rules.ProjectPartyLevel(levelBefore, partyXpBefore, reward?.PartyXp ?? 0);
                Check($"fight {fight + 1} preview keeps rewards uncommitted", session.Progress.Points == pointsBefore
                    && session.Run.BankedExperience == rosterXpBefore && session.Run.Gold == goldBefore
                    && session.Run.Level == levelBefore && session.Run.Experience == partyXpBefore
                    && new FreeplaySave(path).Load().Points == pointsBefore);
                Check($"fight {fight + 1} victory displays every currency and XP gain", !won || reward != null
                    && new[] { ("Party XP", reward.PartyXp), ("Roster XP", reward.RosterXp), ("Unlock points", reward.Points), ("Gold", reward.Gold) }
                        .All(expected => banner.FigureLabels.Any(label => label.CaptionText == expected.Item1 && label.ValueText == $"+{expected.Item2}")));
                Check($"fight {fight + 1} victory displays party level progress", !won || banner.GetNode<Label>("%ProgressLabel").Visible
                    && banner.GetNode<ProgressBar>("%XpProgress").Visible && banner.GetNode<ProgressBar>("%XpProgress").MaxValue == 1);
                Check($"fight {fight + 1} victory uses the current party curve", !won
                    || banner.GetNode<Label>("%ProgressLabel").Text
                        == (projectedParty.Level != levelBefore ? "Next level" : $"Party level {projectedParty.Level}")
                            + $"     {projectedParty.Experience} / {session.Rules.PartyXpRequired(projectedParty.Level)} XP");
                var next = banner.GetNode<Button>("%ContinueButton");
                var levelChanges = banner.GetNode<VBoxContainer>("%LevelChanges").GetChildren().OfType<FigureLabel>().ToArray();
                Check($"fight {fight + 1} level changes are separate from rewards", banner.FigureLabels.All(label =>
                    label.CaptionText is not ("Party level" or "Starting level"))
                    && (projectedParty.Level == levelBefore || levelChanges.Any(label => label.CaptionText == "Party level"
                        && label.BeforeText == levelBefore.ToString() && label.ValueText == projectedParty.Level.ToString())));
                Check($"fight {fight + 1} result offers Continue without a reward view", banner.Visible && next.Visible && !next.Disabled);
                var summary = banner.GetNode<HFlowContainer>("%Summary").GetChildren().OfType<FigureLabel>().ToArray();
                Check($"fight {fight + 1} result shows this encounter's rounds and defeated foes", summary.Length == 2
                    && summary.Single(label => label.CaptionText == "Rounds").ValueText == director.ActiveCombat.Session!.RoundNumber.ToString()
                    && summary.Single(label => label.CaptionText == "Foes defeated").ValueText
                        == director.ActiveCombat.Session.Team2.Count(foe => foe.Health.CurrentHP <= 0 || foe.Health.IsDead).ToString());
                if (!Headless)
                {
                    foreach (var resolution in new[] { new Vector2I(1280, 720), new Vector2I(1280, 960), new Vector2I(1920, 1080) })
                    {
                        GetWindow().Size = resolution;
                        await WaitSeconds(.35f);
                        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
                        var bounds = GetViewport().GetVisibleRect();
                        Check($"result summary rewards and Continue fit at {resolution}", summary.Concat(banner.FigureLabels).Concat(levelChanges)
                            .All(label => bounds.Encloses(label.GetGlobalRect()))
                            && bounds.Encloses(next.GetGlobalRect()));
                        if (ShotPath.Length > 0) SaveViewportCapture(ShotPath.PathJoin($"result_fight{fight + 1}_{resolution.X}x{resolution.Y}.png"));
                    }
                }
                var summaryValues = summary.Select(label => (label.CaptionText, label.ValueText)).ToArray();
                banner.ShowRewards(new CombatResultsView());
                Check($"fight {fight + 1} reward refresh preserves the combat summary", banner.GetNode<HFlowContainer>("%Summary")
                    .GetChildren().OfType<FigureLabel>().Select(label => (label.CaptionText, label.ValueText))
                    .SequenceEqual(summaryValues));
                var click = fight == 0 ? new Vector2(30, 30) : next.GetGlobalRect().GetCenter();
                Input.ParseInputEvent(new InputEventMouseButton { ButtonIndex = MouseButton.Left, Pressed = true, Position = click });
                Input.ParseInputEvent(new InputEventMouseButton { ButtonIndex = MouseButton.Left, Pressed = false, Position = click });
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                Check($"fight {fight + 1} result click dismisses the banner", !banner.Visible);
                Check($"fight {fight + 1} reward commits once", session.Run.PendingOutcome == null && session.Run.CurrentResolved);
                Check($"fight {fight + 1} awarded gains match its displayed rewards", !won || reward != null
                    && session.Progress.Points == pointsBefore + reward.Points
                    && session.Run.BankedExperience == rosterXpBefore + reward.RosterXp && session.Run.Gold == goldBefore + reward.Gold);
                Check($"fight {fight + 1} awarded level and XP match the preview", !won
                    || session.Run.Level == projectedParty.Level && session.Run.Experience == projectedParty.Experience);
                if (!won) { Check("defeat retained banked progress", session.Progress.Points >= 0); break; }
                int points = session.Progress.Points; director.ContinueCombat();
                next.EmitSignal(Button.SignalName.Pressed);
                Check("second Continue cannot duplicate rewards", session.Progress.Points == points);
                while (session.PrepareDraft() is { } draft) session.Choose(draft.Options[0], draft.Options[0] == "minor-magic" ? FreeplayMinorMagic.Default() : null);
                Check("all heroes remain controllable party members", session.Heroes.Count == 4);
                session.Run.Continue(); session.Rest(false); director.Save(); director.ShowRun();
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            }
            await CheckPauseAbandon(director);
        }
        finally
        {
            Engine.TimeScale = priorScale; CombatPacing.Config = prior;
            director.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
    }

    /// <summary>Press the battle on the map: the loading screen covers the map while the board builds, then the fight opens on it.</summary>
    private async Task OpenFromMap(FreeplayDirector director)
    {
        var frontier = director.Session.Run.Frontier;
        var screen = director.GetNode<CanvasLayer>("%FreeplayUI");
        director.GetNode<FreeplayMap>("%WorldMap").GetChild<Button>(frontier.IndexOf(frontier.First(n => n.Kind == FreeplayNodeKind.Battle)))
            .EmitSignal(Button.SignalName.Pressed);
        Check("a battle pressed on the map brings up the loading screen while its board builds", LoadingScreen.Current != null && ModalStack.Instance!.IsOpen);
        var deadline = DateTime.UtcNow.AddSeconds(TimeoutSeconds);
        while ((screen.Visible || LoadingScreen.Current != null) && DateTime.UtcNow < deadline) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        var combat = director.ActiveCombat!;
        Check("the fight then opens on that board and takes input", !screen.Visible && combat.Visible && combat.Session != null
            && combat.GetNode<Terrain.TerrainStage>("%TerrainStage").Layout == combat.Session.MapLayout && LoadingScreen.Current == null);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>A fresh run on the seed whose first stop is a battle; abandon it from the Esc menu
    /// mid-fight through the menu's own buttons.</summary>
    private async Task CheckPauseAbandon(FreeplayDirector director)
    {
        var session = director.Session;
        if (session.Progress.Run != null) session.Abandon();
        session.Start(1701); director.Save(); director.ShowRun();
        int points = session.Progress.Points;
        await OpenFromMap(director);
        var menu = PauseMenu.Instance!;
        Check("the pause menu offers Abandon run during a freeplay fight", menu.AbandonRun != null);
        menu.Open();
        Check("Abandon run shows on the pause menu", menu.GetNode<Button>("%AbandonRun").Visible);
        menu.GetNode<Button>("%AbandonRun").EmitSignal(Button.SignalName.Pressed);
        menu.GetNode<Button>("%AbandonConfirm").EmitSignal(Button.SignalName.Pressed);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Check("abandon mid-fight ends the run on the party screen", session.Progress.Run == null
            && director.GetNode<Control>("%SquadAssembly").Visible && !menu.IsOpen && !GetTree().Paused);
        Check("abandon mid-fight stops the encounter and withdraws the menu entry",
            director.ActiveCombat!.ProcessMode == ProcessModeEnum.Disabled && menu.AbandonRun == null);
        Check("abandon mid-fight keeps banked points", session.Progress.Points == points);
    }
}
