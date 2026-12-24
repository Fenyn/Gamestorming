using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using Ungilded.Story;
using Ungilded.Tutorial.Encounters;

namespace Ungilded.Dev;

/// <summary>
/// Token glow check: Encounter 2 prepared with the real runner, where no token glows, then the body
/// scene over its board. The Player's token glows at satchel height from the line that wakes the book,
/// and the Friend's never does. Rendered, it saves that line over the board.
/// </summary>
public partial class StoryFlowSpike
{
    /// <summary>Metres a glow may be off its target once its move has settled.</summary>
    [Export] public float GlowHeightTolerance { get; set; } = 0.01f;

    private async Task CheckTokenGlow()
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        director.TitleScenePath = "";
        AddChild(director);
        if (director.Runner is not PrologueEncounterRunner runner)
        {
            Check("the Prologue uses the real encounter runner", false);
            director.QueueFree();
            return;
        }
        var box = director.Dialogue;
        await runner.Prepare(2);
        director.Fade.SetOpaque(false);

        var friend = runner.TokenOf(Friend);
        var player = runner.TokenOf(Player);
        Check("Encounter 2 has both hero tokens", friend != null && player != null);
        if (friend == null || player == null)
        {
            runner.Release(2);
            director.QueueFree();
            return;
        }
        Check("no hero token glows in Encounter 2, before the body scene", !friend.GlowLit && !player.GlowLit);

        var sequence = SequenceOf(BodySceneId);
        var play = box.Play(sequence);
        int shown = 0, lit = 0, wrong = 0;
        while (!play.IsCompleted)
        {
            await NextFrame();
            if (box.CurrentLine is not { } line) continue;
            int index = sequence.Lines.IndexOf(line) + 1;
            if (index != shown)
            {
                shown = index;
                lit += player.GlowLit ? 1 : 0;
                wrong += friend.GlowLit || player.GlowLit != (index >= BookLine) || player.GlowLit && !IsCarried(player) ? 1 : 0;
                if (!Headless && index == BookLine)
                {
                    if (box.IsRevealing) box.Advance();
                    await WaitSeconds(friend.GlowMoveSeconds + CaptureSettleSeconds);
                    Capture("glow_book.png");
                }
            }
            box.Advance();
        }
        await WaitSeconds(player.GlowMoveSeconds + CaptureSettleSeconds);
        Check($"the Player's token glows at satchel height from line {BookLine} on, and only there ({lit} lines lit, {wrong} wrong)",
            lit > 0 && wrong == 0);
        Check($"after the body scene the Player's glow is at satchel height ({player.GlowShownHeight:0.00} m) and the Friend's is out",
            player.GlowLit && IsCarried(player) && Mathf.Abs(player.GlowShownHeight - player.GlowHeight) <= GlowHeightTolerance
            && !friend.GlowLit);

        runner.Release(2);
        director.QueueFree();
        await NextFrame();
    }

    private static bool IsCarried(UnitVisual3D token) => Mathf.IsEqualApprox(token.GlowHeight, token.CarriedGlowHeight);
}
