using System.Collections.Generic;

namespace Ungilded.Story;

/// <summary>One hero's name and hit points, as the field shows them between fights.</summary>
public readonly record struct HeroHealth(string Name, int Hp, int MaxHp, bool Dead = false);

/// <summary>Where the director reads the heroes' hit points between fights.</summary>
public interface IPartyHealth
{
    /// <summary>Each hero in party order.</summary>
    IReadOnlyList<HeroHealth> Heroes { get; }
}
