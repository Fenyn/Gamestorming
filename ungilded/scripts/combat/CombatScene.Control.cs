using System.Linq;
using Ungilded.Tutorial;
using Ungilded.UI;
using Godot;

namespace Ungilded.Combat;

/// <summary>The Control button in the log heading and its panel: AI turns and automatic reactions
/// per hero, Plan orders and Overview.</summary>
public partial class CombatScene
{
    /// <summary>The Control button in the log heading. An export, not a %-name, for the same reason
    /// as <see cref="JournalButton"/>.</summary>
    [Export] public CaptionButton ControlButton { get; set; } = null!;

    private ControlPanel _controlPanel = null!;

    /// <summary>The button hides while a modal holds the HUD, like the Journal button.</summary>
    private void BuildControlPanel()
    {
        _controlPanel = GetNode<ControlPanel>("%ControlPanel");
        var hud = GetNode<HudRoot>("%HudRoot");
        ControlButton.SetKeyText("");
        ControlButton.Toggled += on =>
        {
            if (on) _controlPanel.Open(ControlButton.GetGlobalRect());
            else _controlPanel.Close();
        };
        hud.ModalChanged += modal =>
        {
            ControlButton.Visible = !modal;
            if (modal) CloseControlPanel();
        };
        _controlPanel.AiToggled += (id, on) => InEncounter(() =>
        {
            if (CommandableHero(id) is not { } hero) return;
            _session.SetAiToggle(hero, on);
            RefreshControlPanel();
            RefreshBarVisibility();
        });
        _controlPanel.AutoReactToggled += (id, on) =>
        {
            if (CommandableHero(id) is not { } hero) return;
            _session.SetAutoReactions(hero, on);
            RefreshControlPanel();
        };
        _controlPanel.StagingChanged += () => ClearStagedOrder();
        _controlPanel.OverviewPressed += () => { if (!_tacticalHud.ModalActive && !_tacticalFinished) _cameraRig.ToggleOverview(); };
    }

    private PF2e.Core.ICharacter? CommandableHero(int id)
        => _session?.Team1.FirstOrDefault(h => h.UniqueId == id && _session.CanCommand(h));

    /// <summary>One row per hero the player may command.</summary>
    private void RefreshControlPanel()
    {
        if (_session == null) return;
        _controlPanel.Render(_session.Team1.Where(_session.CanCommand)
            .Select(h => new ControlRowView(h.UniqueId, h.Name, _session.IsAiToggled(h), _session.IsAutoReactions(h)))
            .ToList());
    }

    /// <summary>A tutorial restriction that does not name Control, or <see cref="TutorialHooks.ControlLocked"/>,
    /// disables the button and closes the panel.</summary>
    private void RefreshControlLock()
    {
        bool locked = _session?.Tutorial is { } hooks && !hooks.IsCommandAllowed(TutorialHooks.ControlCommand);
        ControlButton.Disabled = locked;
        if (locked) CloseControlPanel();
    }

    private void CloseControlPanel()
    {
        ControlButton.SetPressedNoSignal(false);
        _controlPanel.Close();
    }
}
