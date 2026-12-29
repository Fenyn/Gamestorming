using System.Linq;
using Ungilded.Autoload;

namespace Ungilded.Combat;

/// <summary>The controller's cursor on the board.</summary>
public partial class CombatScene
{
    [Godot.Export] public Ungilded.UI.PadPanels PadPanels { get; set; } = null!;

    private void WirePad()
    {
        _input.PadSource = AimForPad;
        _input.CursorShown = _cameraRig.KeepInView;
        _actionBar.CursorOut = () => _input.Looking || PadPanels.IsOpen;
        PadPanels.CanOpen = CanOpenPanels;
    }

    private bool FightHoldsInput => _controller != null && _session != null && !_tacticalFinished && !_tacticalHud.ModalActive
        && !_tacticalHud.IntroPlaying && ModalStack.Instance?.IsOpen != true;

    /// <summary>The panels open while nothing is aimed, in an enemy's turn too.</summary>
    private bool CanOpenPanels() => FightHoldsInput && _controller!.Mode == PlayerTurnMode.Idle
        && _tacticalHud is { Journal: not { Visible: true }, Help: not { Visible: true } };

    /// <summary>Null while a screen, a prompt or a finished fight holds the input.</summary>
    private PadAim? AimForPad()
    {
        if (!FightHoldsInput || PadPanels.IsOpen) return null;
        var foes = _session!.Team2.Where(foe => foe.Health?.IsAlive == true).Select(foe => foe.GridPosition).ToList();
        return _controller!.AimForPad(foes);
    }
}
