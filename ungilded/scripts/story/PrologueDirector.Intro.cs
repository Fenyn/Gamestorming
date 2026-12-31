using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.World;

namespace Ungilded.Story;

/// <summary>
/// The intro's hand-off into the field. When a narration beat has a page that reveals what comes next
/// and the next beat is a Field beat (<see cref="PlanIntroField"/>), the field is built behind the
/// narration from <see cref="IntroBuildPages"/> pages before the revealing one (<see cref="BuildIntroField"/>), a few steps a
/// frame so the pages stay smooth, with the party held, only its room lit and the camera on the first key
/// of <see cref="IntroFlyby"/>. A player who turns the pages faster gets the rest of the build at once
/// (<see cref="PoseIntroField"/>). The build waits until then so a host that changes <see cref="FieldScene"/> after the run starts is obeyed: with
/// no field scene there is no field and no flight, and the revealing page shows over black. The
/// revealing page shows the live field behind its text and holds while the camera flies the path down
/// onto the party; an advance cuts the rest of the flight to <see cref="FlybyPath.SettleSeconds"/>. The
/// page fades out as the camera lands, and the Field beat takes the built field with no fade and no
/// rebuild (<see cref="TakeIntroField"/>).
/// </summary>
public partial class PrologueDirector
{
    /// <summary>The camera path over the field behind the narration page that reveals it. Empty plays
    /// that page over black.</summary>
    [Export] public FlybyPath? IntroFlyby { get; set; }

    /// <summary>How many pages before the revealing one the field starts to build.</summary>
    [Export] public int IntroBuildPages { get; set; } = 4;

    /// <summary>The field the intro built behind the narration, once it stands and until the Field beat takes it.</summary>
    public FieldSegment? IntroField => _introPosed ? _intro?.Segment : null;

    private FieldStage? _intro;
    private bool _introPosed;
    private int _introBeat = -1;
    private DialogueSequence? _introPages;
    private Task? _introLanding;

    /// <summary>Plan the field of the Field beat after narration beat <paramref name="index"/>, when one
    /// of <paramref name="pages"/> reveals what comes next and the intro has a path. Any other
    /// narration beat clears the plan.</summary>
    private void PlanIntroField(int index, DialogueSequence pages)
    {
        int field = index + 1;
        while (field < Beats.Count && OtherOpening(Beats[field])) field = Beats[field].Kind == BeatKind.Field ? FieldRunEnd(field) : field + 1;
        bool planned = IntroFlyby is { Keys.Count: > 0 } && field < Beats.Count
            && Beats[field].Kind == BeatKind.Field && Beats[field].FieldScene == null && pages.Lines.Any(l => l.RevealsSet);
        _introBeat = planned ? field : -1;
        _introPages = planned ? pages : null;
    }

    /// <summary>The hold of each intro page. A page shortly before the revealing one starts to build the
    /// planned field; the revealing page flies the camera down onto the party.</summary>
    private Task? HoldIntroPage(DialogueLine line, Task advanced)
    {
        if (_introPages == null) return null;
        int page = _introPages.Lines.IndexOf(line), reveal = _introPages.Lines.ToList().FindIndex(l => l.RevealsSet);
        if (page >= 0 && page >= reveal - IntroBuildPages) BuildIntroField();
        if (line.RevealsSet) PoseIntroField();
        return line.RevealsSet && _intro != null && _introLanding == null ? FlyIntro(_intro.Segment, advanced) : null;
    }

    /// <summary>Start to build the planned field behind the narration once, unless the run has no field scene.</summary>
    /// <param name="overPages">False when the caller runs the build.</param>
    private void BuildIntroField(bool overPages = true)
    {
        if (_intro != null || _introBeat < 0 || FieldScene == null || IntroFlyby == null) return;
        FreeSet();
        if (_prepared != 0) Runner.Release(_prepared);
        _prepared = 0;
        var (screen, exit) = FieldStart(_introBeat, _introBeat + 1);
        _intro = FieldStage.Open(FieldScene, this, World, screen, exit, buildsLater: true);
        _introPosed = false;
        _introLanding = null;
        if (overPages) _ = BuildOverPages(_intro);
    }

    private async Task BuildOverPages(FieldStage stage)
    {
        try
        {
            // The page's own picture fades in first, so no long step lands in the fade.
            await ToSignal(GetTree().CreateTimer(Narration.SceneryFadeSeconds), SceneTreeTimer.SignalName.Timeout);
            if (IsInstanceValid(stage.Segment) && stage.Segment.IsInsideTree()) await stage.Segment.Building.OverFrames(stage.Segment);
        }
        catch (Exception e) { GD.PushError($"[Prologue] the intro's field: {e}"); }
        if (_intro == stage && IsInstanceValid(stage.Segment) && stage.Segment.Building.Done) PoseIntroField();
    }

    /// <summary>Finish the field if any of it is left to build, hold its party and put its camera at the start of
    /// the flight. The narration's own black and scenery cover it, so the overlay's black comes down.</summary>
    private void PoseIntroField()
    {
        if (_introPosed || _intro is not { } stage || !IsInstanceValid(stage.Segment)) return;
        _intro.Segment.Building.Finish();
        _intro.Hold();
        _intro.Segment.Framing.PoseFlyby(IntroFlyby!);
        _introPosed = true;
        Fade.SetOpaque(false);
    }

    /// <summary>Fly the intro path. Completes when the flight has as long left as the page takes to fade
    /// out, so the page is gone as the camera lands. An advance first settles the camera.</summary>
    private async Task FlyIntro(FieldSegment field, Task advanced)
    {
        _introLanding = field.Framing.FlyAsync();
        var near = field.Camera.FlybyNear(Narration.FadeSeconds);
        if (await Task.WhenAny(near, advanced) == advanced) field.Camera.SettleFlyby(IntroFlyby!.SettleSeconds);
        await near;
    }

    /// <summary>The field the intro built for Field beat <paramref name="field"/>, once its camera has
    /// landed, when the beat starts from its own start (<paramref name="from"/> right after it) and the
    /// run still has a field scene. Any other intro field is freed. Null when there is none.</summary>
    private async Task<IFieldStage?> TakeIntroField(int field, int from)
    {
        PoseIntroField();
        var stage = _intro;
        var landing = _introLanding;
        int built = _introBeat;
        _intro = null;
        _introLanding = null;
        _introBeat = -1;
        _introPages = null;
        if (stage == null || !IsInstanceValid(stage.Segment)) return null;
        if (built != field || from != field + 1 || FieldScene == null)
        {
            stage.Close();
            return null;
        }
        if (landing == null) stage.Segment.Framing.LandFlyby();
        else await landing;
        return stage;
    }
}
