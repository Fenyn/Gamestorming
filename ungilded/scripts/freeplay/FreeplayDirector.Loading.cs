using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Data;
using Ungilded.Terrain;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>Opening the save in steps: all at once, or over the frames of a loading screen.</summary>
public partial class FreeplayDirector : ILoadsInSteps
{
    /// <summary>Milliseconds of a frame after which no further step starts while the loading screen shows.</summary>
    private const double LoadingFrameMs = 25;

    /// <summary>Share of the bar still open that each step of a board takes. The steps are not known ahead.</summary>
    private const float BoardStepShare = 0.03f;

    private static float BoardShare(int steps) => 1f - MathF.Pow(1f - BoardStepShare, steps);

    private readonly TaskCompletionSource _opened = new();
    private Action<float>? _loading;
    private float _openShare;

    public Task LoadBehind(Action<float> progress)
    {
        _loading = progress;
        return _opened.Task;
    }

    private async Task OpenBehindLoading(Action<float> progress)
    {
        _ui.Visible = false;
        try { await new StagedWork(OpenSteps()).OverFrames(this, LoadingFrameMs, () => progress(_openShare)); }
        catch (Exception e) { Guard(() => GiveUpTrip(e)); }
        _opened.TrySetResult();
    }

    private IEnumerable<Func<bool>?> OpenSteps()
    {
        if (Home == null) _save = new(ProjectSettings.GlobalizePath(SavePath));
        var progress = Home?.Open() ?? _save.Load(line => GD.PushWarning($"[Freeplay] save repair: {line}"));
        foreach (string id in progress.Party) EnemySpriteMap.Request(HeroSpriteMap.FolderFor(id));
        yield return null;
        Session = new(progress, new(RunLevelXp, StartingLevelXp, MaximumLevel,
            PotionCost, WeaponCost, RuneCost, TravelRestHours, CampRestHours, PartyWinsPerLevel), Home?.Rules, line => GD.PushWarning($"[Freeplay] save repair: {line}"));
        if (Home != null) (Session.HeroState.Absence, Session.HeroState.Barred, Session.HomePrice) = (Home.Absence, () => Home.Barred, Home.GearPrice);
        _loaded = true;
        foreach (var hero in Session.Heroes) OwnHeroHands.Show(hero);
        _openShare = 0.2f;
        if (Session.RunFault is { } fault) throw new InvalidOperationException("The heroes of the trip cannot be built.", fault);
        yield return null;
        if (Session.Progress.Run?.PendingOutcome is { } pending)
        { Session.ResolveCombat(pending); Session.Run.PendingOutcome = null; Save(); }
        if (Home != null)
        {
            if (Session.RunIsOld) { EndRun(true); yield break; }
        }
        else if (Dungeon != null && Session.ReturnOldRun()) Save();
        if (Session.Progress.Run == null)
        {
            _openShare = 0.6f;
            yield return () => progress.Party.All(id => EnemySpriteMap.IsReady(HeroSpriteMap.FolderFor(id)));
            if (Home != null) Home.OpenSetup(ShowCamp);
            else ShowCamp();
        }
        else if (Session.Run.Current is { Kind: FreeplayNodeKind.Battle or FreeplayNodeKind.Boss } && !Session.Run.CurrentResolved) StartFight();
        else ShowRun();
        _openShare = 1f;
        // The debug commands edit the shared roster and the Freeplay save.
        if (Home == null) Ungilded.Dev.DevJumpMenu.Instance?.BindFreeplay(this);
    }
}
