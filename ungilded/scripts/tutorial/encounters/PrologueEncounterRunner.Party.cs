using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Knowledge;
using Ungilded.Story;

namespace Ungilded.Tutorial.Encounters;

/// <summary>The party menu reads and changes the heroes the runner carries from fight to fight.</summary>
public partial class PrologueEncounterRunner : IPartySource
{
    private static readonly string[] MetCreatures =
    {
        PrologueBestiary.SewerRatId, PrologueBestiary.DireSewerRatId, PrologueBestiary.SewerTyrantId,
        PrologueBestiary.SprigjackId, PrologueBestiary.ViperId, PrologueBestiary.WolfId,
    };

    /// <summary>Builds the heroes when no fight has yet, so a change made before the first fight holds.</summary>
    public IReadOnlyList<ICharacter> Party
    {
        get
        {
            EnsureHeroes();
            return new ICharacter[] { Player, Friend };
        }
    }

    private FieldActions? _actions;

    public FieldActions Actions => _actions ??= new(() => Present, () => Clock.Minute, minutes => Clock.Advance(minutes));

    private readonly Dictionary<ICharacter, HeroLevels> _levels = new();

    /// <summary>The level both heroes reach outside the city walls.</summary>
    [Export] public int OuterWorldLevel { get; set; } = 2;

    /// <summary>The heroes come out beyond the walls. The scene that brings them there calls
    /// <see cref="PrologueDirector.EnterOuterWorld"/>, which comes here. Another call, as after a retry or a Continue, gives nothing more.</summary>
    /// <returns>True when a level now waits in the party menu.</returns>
    public bool EnterOuterWorld() => Party.Count(hero => LevelsOf(hero)?.Reach(OuterWorldLevel) == true) > 0;

    /// <summary>The heroes have been beyond the walls. Read from their levels, which a save keeps. Inside the city there is
    /// no other gear to put on.</summary>
    public bool CanChangeGear => Party.Any(hero => LevelsOf(hero) is { } levels && levels.Level + levels.Waiting >= OuterWorldLevel);

    public HeroLevels? LevelsOf(ICharacter hero)
    {
        if (hero is not PF2eCharacter growing) return null;
        if (!_levels.TryGetValue(hero, out var levels)) _levels[hero] = levels = new(growing);
        return levels;
    }

    public IReadOnlyList<JournalGroupView> KnownCreatures
        => MetCreatures.Where(id => Journal.KnownCount(id) > 0).Select(id =>
        {
            var creature = PrologueBestiary.Find(id)!;
            var facts = CreatureFacts.Facts(creature, creature.StatBlock, fact => Journal.IsFieldRevealed(id, fact));
            return new JournalGroupView(creature.ShownName, "", CreatureFacts.KnownText(facts), creature.StatBlock.CreatureLevel, facts);
        }).ToList();
}
