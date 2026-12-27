using Ungilded.Audio;

namespace Ungilded.Story;

/// <summary>The music and ambience a beat brings. A beat with no score of its own leaves the last one on.</summary>
public partial class PrologueDirector
{
    private static void ScoreBeat(PrologueBeat beat) => SoundBoard.Instance?.EnterScene(ScoreOf(beat));

    private static string ScoreOf(PrologueBeat beat) => "beat:" + (beat.Kind == BeatKind.Card ? "title_card" : beat.Sequence?.Id);
}
