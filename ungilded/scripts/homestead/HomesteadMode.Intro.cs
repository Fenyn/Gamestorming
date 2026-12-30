using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Freeplay;
using Ungilded.Story;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The first morning of a new game: the merchant hands over the farm to the hero and the others.</summary>
public partial class HomesteadMode
{
    [Export] public DialogueSequence IntroTalk { get; set; } = null!;

    /// <summary>Who stands there with the player's own hero, and where: the own hero first, then these in order.</summary>
    [Export] public string[] IntroHeroes { get; set; } = Array.Empty<string>();
    [Export] public Node3D[] IntroSpots { get; set; } = Array.Empty<Node3D>();
    [Export] public Node3D IntroCart { get; set; } = null!;

    /// <summary>Where the player's hero stands once the others have gone, beside the first field.</summary>
    [Export] public Node3D IntroEnd { get; set; } = null!;

    private bool _introducing;

    /// <summary>The hero is made and nobody has slept or gone out yet.</summary>
    private bool IntroIsDue => _arrival == YardArrival.Camp && State is { IntroPending: true, Clock.Day: 1, Roster: { Run: null, Own.Created: true } };

    private void OpenIntro()
    {
        Field.Held = true;
        Hud.Visible = false;
        var cart = CartScene.Instantiate<BuildingStage>();
        IntroCart.AddChild(cart);
        Field.Welcome(cart);
        Stand(IntroSpots);
        _ = PlayIntro(cart);
    }

    private async Task PlayIntro(BuildingStage cart)
    {
        try
        {
            if (!await LoadingScreen.Gone(this)) return;
            bool seen = await Talk(IntroTalk);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
            await Fade.FadeIn(FadeSeconds);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
            Field.PartWays();
            cart.QueueFree();
            Stand([IntroEnd]);
            if (seen)
            {
                State.EndIntro();
                _store.Save();
            }
            EndIntroHold();
            await Fade.FadeOut(FadeSeconds);
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the first morning failed: {e}");
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
            Fade.SetOpaque(false);
            EndIntroHold();
        }
    }

    private void EndIntroHold()
    {
        Hud.Visible = true;
        Field.Held = false;
    }
}
