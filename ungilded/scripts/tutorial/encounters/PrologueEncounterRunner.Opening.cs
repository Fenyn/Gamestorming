using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Look;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// How each fight this runner plays opens and closes. Prepare hangs the battle's own torches and,
/// once the first turn is held, parks the camera on the intro's opening pose behind the black. Run
/// plays the intro with the foe list as the board shows, then slides the HUD in. A win waits for the
/// last death dust and shows the short Victory banner before any victory lines and Treat Wounds
/// (<see cref="EncounterStage.CelebrateWin"/>).
/// </summary>
public partial class PrologueEncounterRunner
{
    /// <summary>Play the encounter intro at the start of every fight.</summary>
    [Export] public bool EncounterIntro { get; set; } = true;

    /// <summary>Show the short Victory banner after every won fight.</summary>
    [Export] public bool VictoryBanner { get; set; } = true;

    private static void HangTorches(CombatScene scene, PrologueBattle battle)
    {
        scene.LanternOnly = true;
        scene.BoardTorches = battle.Torches
            .Select(t => new AuthoredTorch(new Vector2I(t.Wall.x, t.Wall.y), t.Face, 0f)).ToList();
    }

    private void ParkOpening(CombatScene scene)
    {
        if (EncounterIntro && scene.Session != null) scene.ParkIntro();
    }

    /// <summary>The prepared board's opening: the parked intro, then the HUD slides in. A dialogue
    /// that shows by then keeps the HUD hidden until it closes.</summary>
    public async Task PlayOpening()
    {
        var scene = Scene!;
        await scene.PlayParkedIntro();
        if (!_dialogue.IsShowing) await scene.SlideHudIn();
        ShowFightHud();
    }

    /// <summary>From here until Release the fight's HUD shows whenever no dialogue covers it.</summary>
    private void ShowFightHud()
    {
        _fightHudShown = true;
        SyncStoryModal();
    }
}
