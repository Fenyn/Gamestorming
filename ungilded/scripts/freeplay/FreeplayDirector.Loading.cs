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
        catch (Exception e) { ShowFault(e); }
        _opened.TrySetResult();
    }

    private IEnumerable<Func<bool>?> OpenSteps()
    {
        _save = new(ProjectSettings.GlobalizePath(SavePath));
        var progress = _save.Load();
        foreach (string id in progress.Party) EnemySpriteMap.Request(HeroSpriteMap.FolderFor(id));
        yield return null;
        Session = new(progress, new(RunLevelXp, StartingLevelXp, MaximumLevel, FeatCost, HeroCost,
            PotionCost, WeaponCost, RuneCost, TravelRestHours, CampRestHours, PlayingCardCost, PartyWinsPerLevel));
        _loaded = true;
        _openShare = 0.2f;
        yield return null;
        if (Session.Progress.Run?.PendingOutcome is { } pending)
        { Session.ResolveCombat(pending); Session.Run.PendingOutcome = null; Save(); }
        if (Dungeon != null && Session.ReturnOldRun()) Save();
        if (Session.Progress.Run == null)
        {
            var heroes = Session.Progress.Heroes.ToList();
            foreach (string id in heroes)
            {
                Session.PrepareBuild(id);
                _openShare += 0.6f / heroes.Count;
                yield return null;
            }
            yield return () => progress.Party.All(id => EnemySpriteMap.IsReady(HeroSpriteMap.FolderFor(id)));
            ShowCamp();
        }
        else if (Session.Run.Current is { Kind: FreeplayNodeKind.Battle or FreeplayNodeKind.Boss } && !Session.Run.CurrentResolved) StartFight();
        else ShowRun();
        _openShare = 1f;
        Ungilded.Dev.DevJumpMenu.Instance?.BindFreeplay(this);
    }
}
