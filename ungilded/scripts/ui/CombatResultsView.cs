using System.Collections.Generic;
using Ungilded.Combat;
using PF2e.Core;

namespace Ungilded.UI;

/// <summary>One hero's changed figures on the results screen.</summary>
public sealed record ResultMemberRow(PF2eCharacter Member, IReadOnlyList<FigureView> Figures);

/// <summary>One hero's level and XP after a fight.</summary>
/// <param name="Was">The level before the fight.</param>
/// <param name="Experience">XP toward the next level, after the fight.</param>
/// <param name="AtMost">The hero is at the highest level.</param>
public sealed record ResultXpRow(string HeroId, string Name, int Was, int Level, int Experience, int Needed, bool AtMost);

/// <summary>What the results screen shows after a fight. A host fills it; an empty view shows the
/// headline only.</summary>
public sealed record CombatResultsView
{
    public IReadOnlyList<FigureView> Summary { get; init; } = System.Array.Empty<FigureView>();
    /// <summary>The party heroes who died in the fight.</summary>
    public IReadOnlyList<FallenHero> Dead { get; init; } = System.Array.Empty<FallenHero>();

    public IReadOnlyList<FigureView> Figures { get; init; } = System.Array.Empty<FigureView>();
    public IReadOnlyList<FigureView> LevelChanges { get; init; } = System.Array.Empty<FigureView>();
    public IReadOnlyList<DetailFieldValue> Unlocks { get; init; } = System.Array.Empty<DetailFieldValue>();
    public IReadOnlyList<ResultMemberRow> Members { get; init; } = System.Array.Empty<ResultMemberRow>();
    public IReadOnlyList<string> Notes { get; init; } = System.Array.Empty<string>();

    /// <summary>A bar for each hero, when the heroes have a level each.</summary>
    public IReadOnlyList<ResultXpRow> HeroXp { get; init; } = System.Array.Empty<ResultXpRow>();

    /// <summary>Progress bar fill from 0 to 1; null hides the bar.</summary>
    public double? Progress { get; init; }
    public string ProgressLabel { get; init; } = "";
}
