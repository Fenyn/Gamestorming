using System.Threading.Tasks;
using Godot;
using Ungilded.Combat;
using Ungilded.Story;
using Ungilded.Tutorial.Encounters;

namespace Ungilded.Dev;

/// <summary>
/// Token glow check: Encounter 2 prepared with the real runner, where no token glows, then the body
/// scene over its board, where none does either.
/// </summary>
public partial class StoryFlowSpike
{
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
        int lit = 0;
        while (!play.IsCompleted)
        {
            await NextFrame();
            lit += friend.GlowLit || player.GlowLit ? 1 : 0;
            box.Advance();
        }
        Check($"no hero token glows through the book scene ({lit} frames)", lit == 0);

        runner.Release(2);
        director.QueueFree();
        await NextFrame();
    }

    private static bool IsCarried(UnitVisual3D token) => Mathf.IsEqualApprox(token.GlowHeight, token.CarriedGlowHeight);
}
