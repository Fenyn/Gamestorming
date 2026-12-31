using System.Reflection;
using Ungilded.Data;
using Ungilded.Story;
using Ungilded.World;

namespace Ungilded.HostTests;

/// <summary>A story save outlives a damaged file and a new version of the game, and holds all of the run's field state.</summary>
[TestFixture]
public class StorySaveFileTests
{
    /// <summary>A save as version 1 first wrote it, before HP, gear, levels, steps and the minimap were added. Never change it.</summary>
    private const string FirstVersion1 = """
        {
          "Version": 1,
          "Field": { "Seed": 41, "PlayedSpots": ["s3_lower_walkway:3"], "BeatenRoamers": ["s8_approach:R1"] },
          "Place": { "Screen": "s7_cistern", "Exit": "A", "X": 4, "Y": 6 },
          "Accessories": [{ "Accessory": "Book", "Speaker": "The Friend", "State": "Carried" }],
          "Party": { "Heroes": [{ "Wounded": 1, "Items": [{ "Id": "acid-flask-lesser", "Lifetime": "Permanent", "Count": 3 }] }] }
        }
        """;

    /// <summary>State of <see cref="WorldState"/> that a save leaves out on purpose.</summary>
    private static readonly Dictionary<string, string> NotSaved = new()
    {
        [nameof(WorldState.Tutorial)] = "The parked Tutorial has no save points.",
    };

    private string _folder = "", _path = "";
    private readonly List<string> _log = new();

    [SetUp]
    public void SetUp()
    {
        _folder = Directory.CreateTempSubdirectory("ungilded-story-save").FullName;
        _path = Path.Combine(_folder, "story_save.json");
        _log.Clear();
    }

    [TearDown]
    public void TearDown() => Directory.Delete(_folder, recursive: true);

    [Test]
    public void FirstVersion1Save_StillOpens()
    {
        var save = StorySaveFile.Parse(FirstVersion1);
        var world = save.Field.ToWorld();
        Assert.Multiple(() =>
        {
            Assert.That(world.PlayedSpots, Is.EquivalentTo(new[] { ("s3_lower_walkway", "3") }));
            Assert.That(world.BeatenRoamers, Is.EquivalentTo(new[] { ("s8_approach", "R1") }));
            Assert.That((save.Place.Screen, save.Place.X, save.Place.Y), Is.EqualTo(("s7_cistern", 4, 6)));
            Assert.That(save.Accessories.Single().State, Is.EqualTo(AccessoryState.Carried));
            Assert.That(save.Party.Heroes.Single().Items.Single().Count, Is.EqualTo(3));
            Assert.That(save.Party.Heroes.Single().Hp, Is.Null);
        });
    }

    [Test]
    public void DamagedSave_OpensTheOneBeforeIt_AndTheNextWriteKeepsBoth()
    {
        Write(seed: 1);
        Write(seed: 2);
        File.WriteAllText(_path, "{ broken");

        Assert.That(Read()?.Field.Seed, Is.EqualTo(1));

        Write(seed: 3);
        Assert.Multiple(() =>
        {
            Assert.That(Read()?.Field.Seed, Is.EqualTo(3));
            Assert.That(StorySaveFile.Parse(File.ReadAllText(SafeFile.BackupOf(_path))).Field.Seed, Is.EqualTo(1), "the damaged file must not replace the good backup");
            Assert.That(Directory.GetFiles(_folder, "*.unreadable-*").Select(File.ReadAllText), Is.EqualTo(new[] { "{ broken" }));
        });
    }

    [Test]
    public void SaveFromANewerGame_IsNotOpened_AndNotLost()
    {
        Write(seed: 1);
        Write(seed: 2);
        string newer = File.ReadAllText(_path).Replace($"\"Version\": {StorySave.CurrentVersion}", $"\"Version\": {StorySave.CurrentVersion + 1}");
        File.WriteAllText(_path, newer);

        Assert.That(Read(), Is.Null, "its older backup must not pass for it");

        Write(seed: 3);
        Assert.That(Directory.GetFiles(_folder, "*.unreadable-*").Select(File.ReadAllText), Is.EqualTo(new[] { newer }));
    }

    /// <summary>New run state that nobody added to <see cref="FieldSave"/> fails here instead of vanishing on Continue.</summary>
    [Test]
    public void EveryPartOfTheFieldState_IsInTheSave()
    {
        var saved = typeof(FieldSave).GetProperties().Select(p => p.Name).ToHashSet();
        var lost = typeof(WorldState).GetProperties(BindingFlags.Public | BindingFlags.Instance).Select(p => p.Name)
            .Where(name => !saved.Contains(name) && !NotSaved.ContainsKey(name));
        Assert.That(lost, Is.Empty, "Add it to FieldSave, Of and ToWorld, or to NotSaved with the reason.");
    }

    [Test]
    public void FullFieldState_ComesBackFromTheDisk()
    {
        var world = new WorldState { Seed = 7 };
        world.CountSteps(new[] { "woke" });
        world.PassDayTo(0.5f);
        world.SaidGates.Add("gate:s5:B");
        world.LeftBeats.Add("intro");
        world.ExploredOf("s1", 3, 2).Add(2, 1);
        int n = 0;
        foreach (var pairs in new[] { world.PlayedSpots, world.UsedExits, world.DrainedExits, world.UnlockedExits, world.BeatenRoamers, world.BeatenPacks })
            pairs.Add(("s1", $"id{n++}"));
        StorySaveFile.Write(_path, new StorySave { Field = FieldSave.Of(world) }, _log.Add);

        var back = Read()!.Field.ToWorld();

        Assert.Multiple(() =>
        {
            Assert.That(back.Seed, Is.EqualTo(7));
            Assert.That(back.Steps, Is.EquivalentTo(new[] { "woke" }));
            Assert.That(back.DayShare, Is.EqualTo(0.5f));
            Assert.That(back.SaidGates, Is.EquivalentTo(new[] { "gate:s5:B" }));
            Assert.That(back.LeftBeats, Is.EquivalentTo(new[] { "intro" }));
            Assert.That(back.Explored["s1"].Has(2, 1), Is.True);
            Assert.That(back.Explored["s1"].Has(0, 0), Is.False);
            Assert.That(new[] { back.PlayedSpots, back.UsedExits, back.DrainedExits, back.UnlockedExits, back.BeatenRoamers, back.BeatenPacks }
                .Select(p => p.Single()), Is.EqualTo(Enumerable.Range(0, 6).Select(i => ("s1", $"id{i}"))));
        });
    }

    private void Write(int seed) => StorySaveFile.Write(_path, new StorySave { Field = { Seed = seed } }, _log.Add);

    private StorySave? Read() => StorySaveFile.Read(_path, _log.Add, out _);
}
