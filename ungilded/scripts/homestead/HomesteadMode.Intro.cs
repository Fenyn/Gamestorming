using System;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The first morning of a new game: the party brings the merchant's cart up the valley road, names the homestead, and gets the
/// farm from her.</summary>
public partial class HomesteadMode
{
    [Export] public DialogueSequence RoadTalk { get; set; } = null!;
    [Export] public DialogueSequence IntroTalk { get; set; } = null!;
    [Export] public Caravan Caravan { get; set; } = null!;
    [Export] public HomeNamePanel Naming { get; set; } = null!;

    /// <summary>Who comes with the player's own hero. The spots are for the own hero first, then for these in order.</summary>
    [Export] public string[] IntroHeroes { get; set; } = Array.Empty<string>();

    /// <summary>Where the cart and the party stop on the road, and how far they come.</summary>
    [Export] public Node3D RoadCart { get; set; } = null!;
    [Export] public Node3D[] RoadSpots { get; set; } = Array.Empty<Node3D>();
    [Export] public float RoadMetres { get; set; } = 17f;

    /// <summary>Metres left before the last line of the road for a player who reads fast. A dark moment skips the rest.</summary>
    [Export] public float RoadEndMetres { get; set; } = 3f;

    /// <summary>The same on the farm.</summary>
    [Export] public Node3D IntroCart { get; set; } = null!;
    [Export] public Node3D[] IntroSpots { get; set; } = Array.Empty<Node3D>();
    [Export] public float FarmMetres { get; set; } = 3.5f;

    /// <summary>Seconds they walk before the first line.</summary>
    [Export] public float WalkSeconds { get; set; } = 1.6f;

    private bool _introducing;

    /// <summary>The hero is made and nobody has slept or gone out yet.</summary>
    private bool IntroIsDue => _arrival == YardArrival.Camp && State is { IntroPending: true, Clock.Day: 1, Roster: { Run: null, Own.Created: true } };

    private void OpenIntro()
    {
        Field.Held = true;
        Hud.Visible = false;
        Caravan.SetOut(RoadCart, RoadSpots, RoadMetres);
        Field.Framing.FrameTalk(close: true);
        Field.Camera.SnapToFollowTarget();
        _ = PlayIntro();
    }

    private async Task PlayIntro()
    {
        try
        {
            if (!await LoadingScreen.Gone(this)) return;
            bool seen = await Talk(RoadTalk, OnTheRoad, NameHome);
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
            Fade.SetOpaque(true);
            Caravan.Leave();
            GoToFarm();
            Caravan.SetOut(IntroCart, IntroSpots, FarmMetres);
            Field.Camera.SnapToFollowTarget();
            Field.Framing.FrameTalk(close: true);
            _ = Fade.FadeOut(FadeSeconds);
            seen &= await Talk(IntroTalk, AtTheFarm, () => Fade.FadeIn(FadeSeconds));
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
            Fade.SetOpaque(true);
            if (seen) State.EndIntro();
            EndIntroHold();
            if (seen) _store.Save();
            await Fade.FadeOut(FadeSeconds);
        }
        catch (Exception e)
        {
            GD.PushError($"[Homestead] the first morning failed: {e}");
            if (!IsInstanceValid(this) || !IsInsideTree()) return;
            EndIntroHold();
            Fade.SetOpaque(false);
        }
    }

    private async Task OnTheRoad(DialogueLine line)
    {
        if (line == RoadTalk.Lines[0]) await ToSignal(After(WalkSeconds), SceneTreeTimer.SignalName.Timeout);
        if (line != RoadTalk.Lines[^1]) return;
        if (Caravan.Left > RoadEndMetres)
        {
            await Fade.FadeIn(FellFadeSeconds);
            if (!IsInsideTree()) return;
            Caravan.SkipTo(RoadEndMetres);
            await Fade.FadeOut(FellFadeSeconds);
        }
        await Caravan.Arrived;
    }

    private async Task NameHome()
    {
        State.HomeName = await Naming.Ask(State.HomeName ?? "");
        if (IsInsideTree()) await Fade.FadeIn(FadeSeconds);
    }

    private async Task AtTheFarm(DialogueLine line)
    {
        if (line != IntroTalk.Lines[0]) return;
        await Caravan.Arrived;
        if (IsInsideTree()) await Caravan.SetDown();
    }

    /// <summary>The others and the cart are gone, and the player walks from where the talk left their hero.</summary>
    private void EndIntroHold()
    {
        Caravan.Leave();
        Field.People.PartWays();
        GoToFarm();
        Field.Party.Walker?.Teleport(IntroSpots[0].GlobalPosition);
        Field.Camera.SnapToFollowTarget();
        Hud.Visible = true;
        Field.Held = false;
    }
}
