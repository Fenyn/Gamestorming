using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>A hero the player moves hits an archon's ally: the shield shows after the hero's roll and before the damage it cuts.</summary>
[TestFixture, NonParallelizable]
public class ArchonOrderHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private static ICharacter Monster(string slug)
    {
        string file = Directory.EnumerateFiles(HostData.PacksRoot, slug + ".json", SearchOption.AllDirectories).First();
        return CreatureFactory.Create(PF2e.Import.CreatureImporter.Import(file), 2);
    }

    [Test]
    public async Task TheShieldShowsBetweenTheRollAndTheDamage()
    {
        PF2eCharacter hero = PresetCharacters.BuildPlayer(1), friend = PresetCharacters.BuildRecruit(1);
        ICharacter ally = Monster("cassisian"), zoaem = Monster("zoaem");
        var session = new CombatSession();
        var shown = new List<(BattleEventType Type, ICharacter? Source)>();
        var done = new TaskCompletionSource<ActionExecutionResult>(TaskCreationOptions.RunContinuationsAsynchronously);
        try
        {
            session.Setup(new() { GridWidth = 14, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true, RngSeed = 7,
                Party = { (hero, new PF2eVec(4, 4)), (friend, new PF2eVec(1, 1)) }, Enemies = { (ally, new PF2eVec(5, 4)), (zoaem, new PF2eVec(6, 4)) } });
            bool recording = false;
            session.SetPresenter(e =>
            {
                if (recording && e.Type is BattleEventType.AttackRolled or BattleEventType.AbilityStarted or BattleEventType.DamageDealt) shown.Add((e.Type, e.Source));
                return Task.CompletedTask;
            });
            session.PlayerTurnStarted += async who =>
            {
                if (who != hero) { session.RequestEndPlayerTurn(); return; }
                try
                {
                    recording = true;
                    zoaem.Actions!.RefillActions();
                    session.Runtime!.Random.EnqueueD20(20);
                    done.TrySetResult(await session.PlayerActions.ExecuteStrike(hero, ally));
                }
                catch (Exception e) { done.TrySetException(e); }
            };
            var loop = session.RunAsync();
            try { Assert.That(await done.Task.WaitAsync(TimeSpan.FromSeconds(30)), Is.EqualTo(ActionExecutionResult.Completed)); }
            finally { session.Runtime?.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
        }
        finally { session.Teardown(); }
        Assert.That(shown.Take(3), Is.EqualTo(new (BattleEventType, ICharacter?)[]
            { (BattleEventType.AttackRolled, hero), (BattleEventType.AbilityStarted, zoaem), (BattleEventType.DamageDealt, hero) }), string.Join(", ", shown));
    }
}
