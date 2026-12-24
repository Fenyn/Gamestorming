using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>The host hands the board's lights to Core: ambient level, placed torches and the
/// Friend's carried lantern. Core then decides every flat check the forecast shows.</summary>
[TestFixture]
public class CombatLightingHostTests
{
    [SetUp]
    public void Load() => HostData.EnsureLoaded();

    [Test]
    public void SetupAmbientWinsOverTheLookAndABoardWithNeitherIsDark()
    {
        Assert.Multiple(() =>
        {
            Assert.That(CombatLightSources.Ambient(LightLevel.BrightLight, LightLevel.Darkness), Is.EqualTo(LightLevel.BrightLight));
            Assert.That(CombatLightSources.Ambient(null, LightLevel.Darkness), Is.EqualTo(LightLevel.Darkness));
            Assert.That(CombatLightSources.Ambient(null, LightLevel.BrightLight), Is.EqualTo(LightLevel.BrightLight));
            Assert.That(CombatLightSources.Ambient(null, null), Is.EqualTo(LightLevel.Darkness));
        });
    }

    [Test]
    public void TorchAndCarriedLanternLightTheBoardAndTheForecastShowsTheFlatCheck()
    {
        var grid = BattleGrid.CreateFlat(30, 6);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var player = PrologueCast.BuildPlayer();
        var friend = PrologueCast.BuildFriend();
        var rat = PrologueBestiary.Create(PrologueBestiary.SewerRatId, teamId: 2);
        grid.PlaceCreature(player, new PF2eVec(1, 1));
        grid.PlaceCreature(friend, new PF2eVec(1, 2));
        grid.PlaceCreature(rat, new PF2eVec(2, 1));
        foreach (var c in new ICharacter[] { player, friend, rat }) scope.Registry.Register(c);
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, PresetSpells.Get);

        var lantern = LightSource.HoodedLantern();
        var torch = LightSource.Torch();
        var lighting = CombatLightSources.Install(scope.Runtime, LightLevel.Darkness,
            new[] { (new PF2eVec(25, 1), torch) }, new[] { ((ICharacter)friend, lantern) });

        Assert.Multiple(() =>
        {
            Assert.That(lighting.LevelAt(new PF2eVec(2, 1)), Is.EqualTo(LightLevel.BrightLight), "lantern 30 ft bright");
            Assert.That(lighting.LevelAt(new PF2eVec(10, 1)), Is.EqualTo(LightLevel.DimLight), "lantern dim to 60 ft");
            Assert.That(lighting.LevelAt(new PF2eVec(14, 1)), Is.EqualTo(LightLevel.Darkness), "past both lights");
            Assert.That(lighting.LevelAt(new PF2eVec(21, 1)), Is.EqualTo(LightLevel.BrightLight), "torch 20 ft bright");
            Assert.That(executor.GetAttackPreview(player, rat)!.FlatCheckDC, Is.EqualTo(0));
        });

        grid.MoveCreature(rat, new PF2eVec(10, 1));
        var dim = executor.GetAttackPreview(player, rat)!;
        Assert.Multiple(() =>
        {
            Assert.That(dim.FlatCheckDC, Is.EqualTo(5));
            Assert.That(FlatCheckText.Tag(dim.FlatCheckDC), Is.EqualTo("Concealed DC 5"));
            Assert.That(FlatCheckText.Note(dim.FlatCheckDC, dim.FlatCheckReason), Does.StartWith("Dim light conceals the target"));
        });

        grid.MoveCreature(friend, new PF2eVec(28, 4));
        Assert.That(lighting.LevelAt(new PF2eVec(2, 1)), Is.EqualTo(LightLevel.Darkness), "the lantern left with the Friend");
        Assert.That(lighting.LevelAt(new PF2eVec(10, 1)), Is.EqualTo(LightLevel.Darkness));
        var dark = executor.GetAttackPreview(player, rat)!;
        Assert.Multiple(() =>
        {
            Assert.That(dark.FlatCheckDC, Is.EqualTo(11));
            Assert.That(FlatCheckText.Tag(dark.FlatCheckDC), Is.EqualTo("Hidden DC 11"));
            Assert.That(dark.FlatCheckReason, Is.EqualTo("darkness"));
        });
    }

    [Test]
    public void PrologueTorchesLightEveryAnchorBrightOverAmbientDarkness()
    {
        for (int n = 1; n <= 4; n++)
        {
            var battle = PrologueMaps.Encounter(n);
            Assert.That(battle.BuildSetup().AmbientLight, Is.Null, $"Encounter {n} takes the sewer look's darkness");
            Assert.That(battle.BuildSetup().LightsCanGoOut, Is.False, $"Encounter {n} keeps the lantern lit");
            var torches = battle.Halo!.Marks.Where(m => m.Kind == SewerBoard.TorchMark)
                .Select(m => (new PF2eVec(m.X, m.Y), LightSource.Torch())).ToList();
            Assert.That(torches, Is.Not.Empty, $"Encounter {n} has torch marks");

            var grid = PF2e.MapGen.MapLayoutGridBuilder.Build(battle.Layout);
            using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
            using var entered = scope.Runtime.Enter();
            var lighting = CombatLightSources.Install(scope.Runtime, LightLevel.Darkness,
                torches, Array.Empty<(ICharacter, LightSource)>());
            foreach (var (name, tile) in battle.Anchors)
                Assert.That(lighting.LevelAt(tile), Is.EqualTo(LightLevel.BrightLight), $"Encounter {n} anchor {name} {tile}");
            Assert.That(Enumerable.Range(0, battle.Width * battle.Height)
                    .Select(i => new PF2eVec(i % battle.Width, i / battle.Width))
                    .Any(t => battle.Layout.IsWalkable(t.x, t.y) && lighting.LevelAt(t) != LightLevel.BrightLight),
                Is.True, $"Encounter {n} keeps some darkness or dim light");
        }
    }
}
