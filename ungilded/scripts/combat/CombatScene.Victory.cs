using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Ungilded.Fx;
using Ungilded.UI;
using Godot;

namespace Ungilded.Combat;

/// <summary>A host's short Victory beat after a won fight: it waits until the last death dust has
/// drifted away, then shows the Victory banner briefly with no Continue.</summary>
public partial class CombatScene
{
    private const string VictoryText = "Victory!";
    private const string DefeatText = "Defeat";

    /// <summary>True while the short Victory banner shows.</summary>
    public bool VictoryFlashShowing => _victoryBanner.Flashing;

    /// <summary>Death dust still drifting on the board.</summary>
    public int DeathDustLeft => _popupLayer.GetChildren().Count(c => c is DeathDust && !c.IsQueuedForDeletion());

    private IEnumerable<UnitVisual3D> Heroes() => _session.Team1.Select(UnitVisual).OfType<UnitVisual3D>();

    /// <summary>Wait for the death dust to finish, then show the Victory banner briefly. Ends when it is gone.</summary>
    public async Task CelebrateVictory(CancellationToken token)
    {
        foreach (var hero in Heroes()) hero.SheatheWeapons();
        while (DeathDustLeft > 0)
        {
            token.ThrowIfCancellationRequested();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        token.ThrowIfCancellationRequested();
        await _victoryBanner.Flash(VictoryText, UiColors.Victory, token, DiedHere);
    }
}
