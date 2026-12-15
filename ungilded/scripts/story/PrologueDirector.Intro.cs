using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.World;

namespace Ungilded.Story;

/// <summary>
/// The intro's hand-off into the field. When a narration beat has a page that reveals what comes next
/// and the next beat is a Field beat (<see cref="PlanIntroField"/>), the field is built behind the
/// narration as the page before the revealing one starts (<see cref="BuildIntroField"/>), with the
/// party held, every room lit and the camera on the first key of <see cref="IntroFlyby"/>. The build
/// waits until then so a host that changes <see cref="FieldScene"/> after the run starts is obeyed: with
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

    /// <summary>The field the intro built behind the narration, until the Field beat takes it.</summary>
    public FieldSegment? IntroField => _intro?.Segment;

    private FieldStage? _intro;
    private int _introBeat = -1;
    private DialogueSequence? _introPages;
    private Task? _introLanding;

    /// <summary>Plan the field of the Field beat after narration beat <paramref name="index"/>, when one
    /// of <paramref name="pages"/> reveals what comes next and the intro has a path. Any other
    /// narration beat clears the plan.</summary>
    private void PlanIntroField(int index, DialogueSequence pages)
    {
        int field = index + 1;
        bool planned = IntroFlyby is { Keys.Count: > 0 } && field < Beats.Count
            && Beats[field].Kind == BeatKind.Field && pages.Lines.Any(l => l.RevealsSet);
        _introBeat = planned ? field : -1;
        _introPages = planned ? pages : null;
    }

    /// <summary>The hold of each intro page. The page before the revealing one builds the planned field;
    /// the revealing page flies the camera down onto the party.</summary>
    private Task? HoldIntroPage(DialogueLine line, Task advanced)
    {
        if (_introPages == null) return null;
        int page = _introPages.Lines.IndexOf(line);
        bool revealsNext = page >= 0 && page + 1 < _introPages.Lines.Count && _introPages.Lines[page + 1].RevealsSet;
        if (revealsNext || line.RevealsSet) BuildIntroField();
        return line.RevealsSet && _intro != null && _introLanding == null ? FlyIntro(_intro.Segment, advanced) : null;
    }

    /// <summary>Build the planned field behind the narration once, unless the run has no field scene.
    /// The narration's own black and scenery cover it, so the overlay's black comes down.</summary>
    private void BuildIntroField()
    {
        if (_intro != null || _introBeat < 0 || FieldScene == null || IntroFlyby == null) return;
        FreeSet();
        if (_prepared != 0) Runner.Release(_prepared);
        _prepared = 0;
        var (screen, exit) = FieldStart(_introBeat, _introBeat + 1);
        var stage = FieldStage.Open(FieldScene, this, World, screen, exit);
        stage.Hold();
        stage.Segment.PoseFlyby(IntroFlyby);
        _intro = stage;
        _introLanding = null;
        Fade.SetOpaque(false);
    }

    /// <summary>Fly the intro path. Completes when the flight has as long left as the page takes to fade
    /// out, so the page is gone as the camera lands. An advance first settles the camera.</summary>
    private async Task FlyIntro(FieldSegment field, Task advanced)
    {
        _introLanding = field.FlyAsync();
        var near = field.Camera.FlybyNear(Narration.FadeSeconds);
        if (await Task.WhenAny(near, advanced) == advanced) field.Camera.SettleFlyby(IntroFlyby!.SettleSeconds);
        await near;
    }

    /// <summary>The field the intro built for Field beat <paramref name="field"/>, once its camera has
    /// landed, when the beat starts from its own start (<paramref name="from"/> right after it) and the
    /// run still has a field scene. Any other intro field is freed. Null when there is none.</summary>
    private async Task<IFieldStage?> TakeIntroField(int field, int from)
    {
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
        if (landing == null) stage.Segment.LandFlyby();
        else await landing;
        return stage;
    }
}
