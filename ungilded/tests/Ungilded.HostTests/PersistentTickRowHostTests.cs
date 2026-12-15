using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// The persistent damage tick row from the engine's own turn-end blow: one row per turn end, each damage type with
/// its damage after defences, temporary HP when it absorbed some, and the HP pair. The type amounts less Temp are
/// the HP change while the creature stays above 0 HP.
/// </summary>
[TestFixture, NonParallelizable]
public class PersistentTickRowHostTests
{
    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private sealed record Tick(string Row, int Amounts, int Temp, int HpChange);

    /// <summary>Apply the persistent damage to a hero at <paramref name="hp"/> HP, end the hero's turn and return
    /// every persistent tick row it produced.</summary>
    private static async Task<List<Tick>> TickAt(int hp, Action<PF2eCharacter>? prepare = null, params (int Amount, DamageType Type)[] persistent)
    {
        var session = new CombatSession();
        var hero = PresetCharacters.BuildPlayer(1);
        var foe = PresetCharacters.BuildRecruit(1, teamId: 2);
        session.Setup(new() { GridWidth = 10, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
            Party = { (hero, new PF2eVec(2, 2)) }, Enemies = { (foe, new PF2eVec(6, 2)) } });
        var entered = session.Runtime!.Enter();
        try
        {
            session.SetPresenter(_ => Task.CompletedTask);
            var turns = session.Runtime.World.Turns;
            turns.StartEncounterWithFixedOrder(new List<ICharacter> { hero, foe });
            hero.Health.SetCurrentHP(hp);
            prepare?.Invoke(hero);
            foreach (var (amount, type) in persistent) hero.Conditions.ApplyPersistentDamage(new DiceFormula(0, 0, amount), type);
            var ticks = new List<Tick>();
            void Record(DamageEvent e)
            {
                if (e.Result.DamageLabel?.StartsWith("Persistent ", StringComparison.Ordinal) != true) return;
                ticks.Add(new Tick(PersistentTickRow.Format(hero.Name, e.Result, e.HpBefore, hero.Health.CurrentHP),
                    PersistentTickRow.Parts(e.Result).Sum(part => part.Amount), e.Result.TempHpAbsorbed,
                    e.HpBefore - hero.Health.CurrentHP));
            }
            hero.Health.OnDamageTaken += Record;
            hero.Health.OnDamageAbsorbed += Record;
            await turns.FinishTurnAsync();
            return ticks;
        }
        finally { session.Teardown(); entered.Dispose(); }
    }

    [Test]
    public async Task OneTypeReadsAsBefore()
    {
        var tick = (await TickAt(15, null, (2, DamageType.Bleed))).Single();
        Assert.That(tick.Row, Does.EndWith("  Bleed 2  HP 15 → 13"));
        Assert.That(tick.Amounts - tick.Temp, Is.EqualTo(tick.HpChange));
    }

    [Test]
    public async Task TwoTypesShareOneRow()
    {
        var tick = (await TickAt(15, null, (2, DamageType.Bleed), (3, DamageType.Acid))).Single();
        Assert.That(tick.Row, Does.EndWith("  Bleed 2  Acid 3  HP 15 → 10"));
        Assert.That(tick.Amounts - tick.Temp, Is.EqualTo(tick.HpChange));
    }

    [Test]
    public async Task ATypeTheDefencesStoppedShowsZero()
    {
        var tick = (await TickAt(15, hero => hero.DefenseProfile.AddResistance(new DamageAffinity { Type = DamageType.Acid, Value = 5 }, this),
            (2, DamageType.Bleed), (3, DamageType.Acid))).Single();
        Assert.That(tick.Row, Does.EndWith("  Bleed 2  Acid 0  HP 15 → 13"));
        Assert.That(tick.Amounts - tick.Temp, Is.EqualTo(tick.HpChange));
    }

    [Test]
    public async Task TemporaryHpShowsAsTemp()
    {
        var tick = (await TickAt(15, hero => hero.Health.GrantTempHP(1), (2, DamageType.Bleed), (3, DamageType.Acid))).Single();
        Assert.That(tick.Row, Does.EndWith("  Bleed 2  Acid 3  Temp 1  HP 15 → 11"));
        Assert.That(tick.Amounts - tick.Temp, Is.EqualTo(tick.HpChange));
    }

    [Test]
    public async Task TemporaryHpThatTakesTheWholeTickStillShowsIt()
    {
        var tick = (await TickAt(15, hero => hero.Health.GrantTempHP(10), (2, DamageType.Bleed))).Single();
        Assert.That(tick.Row, Does.EndWith("  Bleed 2  Temp 2  HP 15 → 15"));
        Assert.That(tick.Amounts - tick.Temp, Is.EqualTo(tick.HpChange));
    }

    [Test]
    public async Task ATickToZeroKeepsTheFullAmounts()
    {
        var tick = (await TickAt(3, null, (2, DamageType.Bleed), (3, DamageType.Acid))).Single();
        Assert.That(tick.Row, Does.EndWith("  Bleed 2  Acid 3  HP 3 → 0"));
    }
}
