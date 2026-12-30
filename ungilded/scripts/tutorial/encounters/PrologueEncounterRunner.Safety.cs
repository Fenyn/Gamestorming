using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using Ungilded.Combat;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// The safety net on every fight this runner plays (<see cref="SafetyNet"/>): each stage gets a
/// <see cref="HeroRescue"/>, each Prepare caps the heroes' dying value and gives their Dying badges
/// the cap hover, and a lost fight holds on the Defeat banner until its button. The Victory banner
/// stays off. Treat Wounds after a win runs from the script (<see cref="EncounterScript"/>). Each
/// first-time tip shows once per run.
/// </summary>
public partial class PrologueEncounterRunner
{
    /// <summary>The house rules for these fights. Null plays the rules as written.</summary>
    [Export] public SafetyNet? Safety { get; set; }

    /// <summary>A hero was rescued: the fallen hero, the rescuer and the HP restored.</summary>
    public event Action<ICharacter, ICharacter, int>? HeroRescued;

    /// <summary>The heroes rescued in the prepared fight.</summary>
    public IReadOnlyCollection<ICharacter> RescuedThisFight => _rescue?.Rescued ?? (IReadOnlyCollection<ICharacter>)Array.Empty<ICharacter>();

    private HeroRescue? _rescue;
    private readonly HashSet<string> _tipsShown = new();

    private void ArmRescue(EncounterStage stage)
    {
        _rescue = null;
        if (Safety == null || _script?.Rescues == false) return;
        _rescue = new HeroRescue(stage, Safety, ClaimTip);
        _rescue.Done += (fallen, rescuer, healed) => HeroRescued?.Invoke(fallen, rescuer, healed);
        Hooks.AfterEventPresented(_rescue.OnEventPresented);
        Hooks.OnTurnStarted(_rescue.OnTurnStarted);
    }

    /// <summary>True the first time a tip id is asked for in a run, so each tip shows once.</summary>
    private bool ClaimTip(string id) => _tipsShown.Add(id);

    /// <summary>The highest dying value damage and recovery checks can give the hero. The sewer's
    /// cap is a house rule that no hero dies by, so it also stays below a Doomed-lowered threshold.</summary>
    private void CapDying(ICharacter hero)
    {
        hero.Health.MaxDyingValue = Safety is { MaxDying: > 0 } net ? net.MaxDying : null;
        hero.Health.DyingNeverKills = hero.Health.MaxDyingValue != null;
    }

    /// <summary>Each hero token's Dying badge carries the net's cap hover.</summary>
    private void ShowDyingHover(CombatScene scene)
    {
        string hover = Safety?.DyingCapHover ?? "";
        foreach (var hero in new ICharacter?[] { Player, Friend })
            if (hero != null && scene.UnitVisual(hero) is { } token) token.Badges.CapHover = hover;
    }

    /// <summary>Each fight starts with the Defeat banner on; a script with its own defeat screen
    /// turns it off for that fight (<see cref="EncounterStage.SkipDefeatBanner"/>).</summary>
    private void ShowResultBanners(CombatScene scene)
    {
        scene.ResultBannerEnabled = Safety?.DefeatBanner == true;
        scene.VictoryBannerEnabled = false;
        scene.DefeatBannerEnabled = true;
        scene.DefeatButtonText = Safety?.DefeatButtonText ?? "";
    }

    /// <summary>After a loss, wait while the Defeat banner shows. The banner goes up as the session
    /// finishes; one frame covers a script that returned first.</summary>
    private async Task HoldDefeatBanner(EncounterStage stage)
    {
        var scene = Scene!;
        if (!scene.ResultShowing) await stage.NextFrame();
        if (!scene.ResultShowing) return;
        var closed = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        void Close() => closed.TrySetResult();
        scene.ResultsContinued += Close;
        try { await closed.Task.WaitAsync(stage.Token); }
        finally { scene.ResultsContinued -= Close; }
    }
}
