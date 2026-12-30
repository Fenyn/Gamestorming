using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using Ungilded.Content;
using Ungilded.Presets;

namespace Ungilded.Freeplay.Setup;

/// <summary>The class of the player's own hero. Every class keeps its own build.</summary>
public sealed class ClassSlot(SetupState state) : SetupSlot(state, "class")
{
    public override SetupItem Row => new(Key, Current!) { Lead = Title };
    public override string Title => "Class";
    public override string? Current => State.Progress.Own!.Class;

    public override IReadOnlyList<SetupSection> Choices(SetupDraft draft)
    {
        var classes = FreeplayRoster.All.Select(hero => hero.Class).Distinct().OrderBy(cls => cls).ToLookup(cls => OwnHeroes.IsOpen(State.Progress, cls));
        var sections = new List<SetupSection> { new("", classes[true].Select(cls => new SetupItem(cls, cls)
        {
            Ticked = cls == Current ? true : null, Note = State.Progress.Own!.Builds.ContainsKey(cls) ? "Saved build" : "",
        }).ToArray()) };
        if (classes[false].Any()) sections.Add(new(SetupState.LockedWord, classes[false].Select(cls => new SetupItem(cls, cls)
        {
            Tone = SetupTone.Dim, NoteTone = SetupTone.Dim, Note = FreeplayUnlocks.HeroStory(FreeplayRoster.OfClass(cls).Id, State.Progress)?.Label ?? "",
        }).ToArray()));
        return sections;
    }

    public override SetupDetail Detail(string choice, SetupDraft draft)
    {
        bool same = choice == Current, open = OwnHeroes.IsOpen(State.Progress, choice);
        var build = same ? State.Build : OwnHeroes.Preview(State.Progress, choice);
        var (was, now) = (State.Hero, same ? State.Hero : PresetCharacters.BuildFreeplay(build, State.Level));
        var (a, b) = (GearReading.Of(was), GearReading.Of(now));
        int left = same ? State.OpenChoices(OwnHero.Id) : FreeplayReadiness.UnassignedChoices(build, State.Level, State.Progress.OpenFor(build.HeroId));
        var facts = new List<SetupFact>
        {
            SetupText.Fact("HP", was.Health.MaxHP, now.Health.MaxHP), SetupText.Fact("AC", a.Ac, b.Ac), SetupText.Fact("Attack", a.Attack, b.Attack, SetupText.Signed),
            new("Damage", a.Damage, b.Damage, b.Average.CompareTo(a.Average)), new("Weapon", a.Weapon, b.Weapon),
            new("Armor", GearPage.ArmorName(FreeplayEquipment.ArmorId(State.Build)), GearPage.ArmorName(FreeplayEquipment.ArmorId(build))),
        };
        facts.AddRange(Spells(was, now));
        if (left > 0) facts.Add(new("Choices", SetupText.Left(left)));
        return new(choice, "") { Facts = facts, Action = !open ? SetupState.LockedWord : same ? "Chosen" : "Choose", Enabled = open && !same };
    }

    /// <summary>How many spells each class has ready, and the names of the new ones by rank.</summary>
    private static IEnumerable<SetupFact> Spells(PF2eCharacter was, PF2eCharacter now)
    {
        var (before, after) = (ByRank(was), ByRank(now));
        int had = before.Sum(rank => rank.Names.Count), has = after.Sum(rank => rank.Names.Count);
        if (had + has == 0) yield break;
        yield return SetupText.Fact("Spells", had, has);
        foreach (var (heading, names) in after)
            yield return new(heading, string.Join(", ", names.GroupBy(name => name).Select(same => same.Count() > 1 ? $"{same.Key} x{same.Count()}" : same.Key)));
    }

    private static List<(string Heading, List<string> Names)> ByRank(PF2eCharacter hero)
    {
        if (hero.Spellcasting is not { } casting) return [];
        var ranks = Enumerable.Range(0, casting.HighestSlotRank + 1).Select(rank => (SpellsPage.RankName(rank), FreeplaySpellbook.Assigned(hero, rank).Select(SpellsPage.Name).ToList()))
            .Append(("Focus", casting.LeveledSpells.Where(spell => spell.Spell.IsFocusSpell).Select(SpellsPage.Name).ToList()));
        return ranks.Where(rank => rank.Item2.Count > 0).ToList();
    }

    public override bool Act(string choice, SetupDraft draft)
    {
        if (!OwnHeroes.SetClass(State.Progress, choice)) return false;
        State.Refresh();
        return true;
    }
}
