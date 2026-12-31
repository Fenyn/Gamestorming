using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>The lines of the heroes about their day.</summary>
public partial class HeroRounds
{
    [Export(PropertyHint.File, "*.json")] public string TalkFile { get; set; } = "";

    private HeroTalks? _talks;

    private void ReadTalks(IEnumerable<string> heroes)
    {
        try
        {
            _talks = HeroTalks.Parse(FileAccess.GetFileAsString(TalkFile));
        }
        catch (Exception e)
        {
            GD.PushError($"[Talks] {TalkFile} can't be read, so no hero can be talked to: {e.Message}");
            return;
        }
        foreach (string hero in heroes.Where(hero => !_talks.Has(hero))) GD.PushWarning($"[Talks] {hero} has no line in {TalkFile}, so they can't be talked to.");
    }

    private TalkEntry[] TalksOf(string hero) => _talks?.Now(hero, Field.Actors.Speakers.FirstOrDefault(name => name.Value == hero).Key ?? hero.Capitalize()) ?? [];

    /// <summary>The talk with the hero is over. The next one has their next line.</summary>
    public void TalkedTo(string hero)
    {
        _talks?.Turn(hero);
        if (_here.TryGetValue(hero, out var round) && IsInstanceValid(round.Person)) round.Person.Talks = TalksOf(hero);
    }
}
