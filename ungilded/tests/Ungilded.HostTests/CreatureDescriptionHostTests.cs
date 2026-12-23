using Ungilded.Data;

namespace Ungilded.HostTests;

/// <summary>The pack describes these two in grey; the host text names the colours of their art.</summary>
[TestFixture]
public class CreatureDescriptionHostTests
{
    [OneTimeSetUp]
    public void LoadPacks() => HostData.EnsureLoaded();

    [TestCase("hobgoblin-soldier", "have orange skin", "ashen")]
    [TestCase("xulgath-warrior", "has plum or gray scales", "ashen")]
    public void DescriptionNamesTheArtColours(string slug, string expected, string removed)
    {
        var creature = new PackLoader(HostData.PacksRoot).LoadCreatureFile("pathfinder-monster-core", slug);
        Assert.That(creature.Description, Does.Contain(expected));
        Assert.That(creature.Description, Does.Not.Contain(removed));
    }
}
