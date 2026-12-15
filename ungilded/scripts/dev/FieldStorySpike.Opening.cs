using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;

namespace Ungilded.Dev;

/// <summary>
/// The opening of Encounter 1 on the field (plan: design/onboarding/sewer_polish.md, E12). Once the
/// real runner has prepared the fight, the camera holds the intro's opening pose behind the HUD and
/// the foe list reads "Sewer Rat" with the New tag, since the party has met no rat yet. The runner's
/// opening then plays the intro with the HUD hidden, and the HUD slides in once the camera lands.
/// </summary>
public partial class FieldStorySpike
{
    private async Task CheckStoryOpening()
    {
        var scene = _encounterRunner?.Scene;
        if (scene == null)
        {
            Check("opening: the real runner prepared a combat scene", false);
            return;
        }
        string list = string.Join(", ", scene.IntroFoes.Select(f => $"{f.Label}{(f.IsNew ? " (new)" : "")}"));
        Check($"opening: Encounter 1's foe list is one Sewer Rat the party has not met ({list})",
            scene.IntroFoes.Count == 1 && scene.IntroFoes[0] is { Name: "Sewer Rat", Count: 1, IsNew: true });
        Check("opening: after Prepare the camera holds the intro's opening pose and the HUD is hidden",
            scene.IntroParked && !scene.HudVisible);

        int introFrames = 0, hudDuringIntro = 0;
        string title = "";
        void Watch()
        {
            if (!scene.IntroPlaying) return;
            introFrames++;
            if (scene.HudVisible) hudDuringIntro++;
            if (title.Length == 0) title = scene.IntroTitleShown;
        }
        GetTree().ProcessFrame += Watch;
        try { await _encounterRunner!.PlayOpening(); }
        finally { GetTree().ProcessFrame -= Watch; }

        Check($"opening: the intro played for {introFrames} frames with the title \"{title}\" and the HUD hidden ({hudDuringIntro} frames shown)",
            introFrames > 0 && hudDuringIntro == 0 && title == "Sewer Rat New");
        Check("opening: the HUD is in place once the opening ends, and the camera is free",
            scene.HudVisible && !scene.HudSliding && !scene.IntroPlaying && !scene.IntroParked);
    }
}
