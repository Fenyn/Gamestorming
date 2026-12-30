using System.Threading.Tasks;
using Godot;
using Ungilded.Homestead;

namespace Ungilded.Story;

/// <summary>Freeplay opens once the player has played the Prologue to its end.</summary>
public partial class PrologueDirector
{
    /// <summary>An <see cref="UnlockNotice"/>, shown the first time only.</summary>
    [Export] public PackedScene FreeplayNotice { get; set; } = null!;

    private async Task EarnFreeplay()
    {
        if (Runner.Scripted || !FreeplayStart.InBuild || Unlocks.Freeplay) return;
        await Fade.FadeIn(BlackoutSeconds);
        Unlocks.EarnFreeplay();
        var notice = FreeplayNotice.Instantiate<UnlockNotice>();
        AddChild(notice);
        await notice.Play();
        notice.QueueFree();
    }
}
