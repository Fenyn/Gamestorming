namespace Ungilded.Story;

/// <summary>A party side that can show the leader without the other hero, while they have not met. The other hero stays built
/// and is saved as usual.</summary>
public interface IPartyOfOne
{
    bool Alone { get; set; }
}
