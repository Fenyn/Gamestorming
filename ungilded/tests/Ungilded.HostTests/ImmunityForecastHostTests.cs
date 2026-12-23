using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Import;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.Knowledge;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>A forecast names the immunity that stops an action once the journal has revealed the creature's immunities.</summary>
[TestFixture, NonParallelizable]
public class ImmunityForecastHostTests
{
    [OneTimeSetUp]
    public void LoadPacks() => HostData.EnsureLoaded();

    private static Forecast Demoralize(string slug, CreatureKnowledgeField known = CreatureKnowledgeField.None, bool deafened = false)
    {
        var journal = new MonsterJournal();
        var hero = PrologueCast.BuildPlayer();
        hero.Skills.SetProficiency(Skill.Intimidation, ProficiencyLevel.Trained);
        string file = Directory.EnumerateFiles(Path.Combine(HostData.PacksRoot, "pathfinder-monster-core"), slug + ".json", SearchOption.AllDirectories).Single();
        var monster = CreatureFactory.Create(CreatureImporter.Import(file), 2);
        journal.MarkEncountered(monster.CreatureStats!.KnowledgeId, monster.Name);
        if (known != CreatureKnowledgeField.None) journal.Reveal(monster.CreatureStats.KnowledgeId, DegreeOfSuccess.Success, forced: new[] { known });
        var grid = BattleGrid.CreateFlat(9, 5);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null, knowledge: journal);
        grid.PlaceCreature(hero, new PF2eVec(1, 2));
        grid.PlaceCreature(monster, new PF2eVec(2, 2));
        scope.Registry.Register(hero);
        scope.Registry.Register(monster);
        hero.Actions.RefillActions();
        if (deafened) monster.Conditions.AddCondition(PF2e.Conditions.ConditionDatabase.Instance!.Deafened);
        return new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, PresetSpells.Get)
            .GetAbilityTargetPreview(hero, "demoralize", monster.GridPosition) ?? throw new AssertionException("no forecast");
    }

    [Test]
    public void AKnownImmunityShowsBeforeTheActionIsSpent()
    {
        var result = Demoralize("scarecrow", CreatureKnowledgeField.Immunities).Result;
        Assert.That((result?.Effect, result?.Parts.Single()), Is.EqualTo(("Immune", new ResultPart("Immune", "fear"))));
    }

    [Test]
    public void AnUnknownImmunityReadsLikeAnyOtherCreature()
    {
        var unknown = Demoralize("scarecrow").Result!;
        var other = Demoralize("cinder-rat").Result!;
        Assert.That(unknown.Effect, Is.EqualTo(other.Effect).And.Contains("Frightened"));
        Assert.That(unknown.PerDegree, Is.EqualTo(other.PerDegree));
    }

    [Test]
    public void ADeafenedCreatureShowsAsImmuneToSoundBeforeTheBestiaryKnowsAnything()
        => Assert.That(Demoralize("cinder-rat", deafened: true).Result?.Effect, Is.EqualTo("Immune"));

    [Test]
    public void ACreatureThatCanBeFrightenedShowsTheEffect()
        => Assert.That(Demoralize("cinder-rat", CreatureKnowledgeField.Immunities).Result?.Effect, Does.Contain("Frightened"));
}
