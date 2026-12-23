using System.Linq;
using Ungilded.Settings;
using Ungilded.Tutorial;
using Ungilded.UI;
using Godot;

namespace Ungilded.Combat;

/// <summary>The hero faces in the corner, autobattle for one hero or all, and the options that
/// change how orders and reactions resolve.</summary>
public partial class CombatScene
{
    /// <summary>The corner strip: hero faces, autobattle for all, Journal.</summary>
    [Export] public HeroFaceStrip HeroFaces { get; set; } = null!;

    private bool _autoReactions;
    private bool _planOrders;

    private void BuildHeroFaces()
    {
        var hud = GetNode<HudRoot>("%HudRoot");
        HeroFaces.AutobattleToggled += SetAutobattle;
        HeroFaces.AllToggled += SetAllPlayerAi;
        hud.ModalChanged += _ => RefreshControlLock();
        _input.OverviewRequested += () => { if (!_tacticalHud.ModalActive && !_tacticalFinished) _cameraRig.ToggleOverview(); };
    }

    /// <summary>Leave one hero to the AI, or take it back. The session's AutobattleChanged refreshes the HUD.</summary>
    private void SetAutobattle(int heroId, bool on) => InEncounter(() =>
    {
        if (CommandableHero(heroId) is { } hero) _session.SetAiToggle(hero, on);
    });

    private void SetActorAutobattle(bool on)
    {
        if (_session?.CurrentActor is { } actor) SetAutobattle(actor.UniqueId, on);
    }

    private void OnAutobattleChanged()
    {
        _strip.Rebuild();
        RefreshBarVisibility();
    }

    private PF2e.Core.ICharacter? CommandableHero(int id)
        => _session?.Team1.FirstOrDefault(h => h.UniqueId == id && _session.CanCommand(h));

    /// <summary>A tutorial restriction that does not name Control, or <see cref="TutorialHooks.ControlLocked"/>,
    /// locks the faces; a modal locks the Journal button too.</summary>
    private void RefreshControlLock()
    {
        bool modal = _tacticalHud.ModalActive;
        HeroFaces.Journal.Disabled = modal;
        HeroFaces.Locked = modal || (_session?.Tutorial is { } hooks && !hooks.IsCommandAllowed(TutorialHooks.ControlCommand));
    }

    /// <summary>Automatic reactions at the start of a fight: the player's option for each hero the
    /// player commands. Off leaves what the host set.</summary>
    private void ApplyAutoReactions()
    {
        _autoReactions = UserSettings.AutoReactions;
        if (_autoReactions) SetAutoReactions(true);
    }

    private void SetAutoReactions(bool on)
    {
        if (_session == null) return;
        foreach (var hero in _session.Team1.Where(_session.CanCommand)) _session.SetAutoReactions(hero, on);
    }

    /// <summary>An option changed: apply what it changes in the running fight.</summary>
    private void ApplyOrderSettings()
    {
        if (_autoReactions != UserSettings.AutoReactions) SetAutoReactions(_autoReactions = UserSettings.AutoReactions);
        if (_planOrders == UserSettings.PlanOrders) return;
        _planOrders = UserSettings.PlanOrders;
        if (_session != null) ClearStagedOrder();
    }
}
