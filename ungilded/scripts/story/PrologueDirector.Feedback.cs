namespace Ungilded.Story;

public partial class PrologueDirector
{
    private PrologueBeat? _startedBeat;

    /// <summary>The beat that plays, as <see cref="PrologueBeat.Describe"/> names it, for a tester's report.</summary>
    public string BeatNow => _startedBeat?.Describe() ?? "";
}
