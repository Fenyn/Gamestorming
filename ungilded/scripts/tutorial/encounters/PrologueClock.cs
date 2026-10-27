namespace Ungilded.Tutorial.Encounters;

/// <summary>Minutes since the Prologue's daily preparations. Treat Wounds immunity and versatile
/// vial regain read it.</summary>
public sealed class PrologueClock
{
    public long Minute { get; private set; }

    public void Advance(long minutes)
    {
        if (minutes > 0) Minute += minutes;
    }

    public void Reset() => Minute = 0;
}
