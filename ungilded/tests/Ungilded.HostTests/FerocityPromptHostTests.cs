using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.RuleEvents.Features;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>
/// orc-ferocity.json: "You would be reduced to 0 Hit Points but not immediately killed." The host shows the
/// same reaction prompt for damage that is no Strike (persistent damage at the end of the hero's turn), and
/// after a Shield Block on the same blow while the hero still has a reaction.
/// </summary>
[TestFixture, NonParallelizable]
public class FerocityPromptHostTests
{
    private const string OrcFerocity = "Orc Ferocity";

    [OneTimeSetUp] public void Load() => HostData.EnsureLoaded();

    private sealed class Board : IDisposable
    {
        public readonly CombatSession Session = new();
        public readonly PF2eCharacter Hero;
        public readonly PF2eCharacter Enemy;
        public readonly List<ReactionPromptView> Prompts = new();
        public EncounterRuntime Runtime => Session.Runtime!;

        public Board()
        {
            Hero = PresetCharacters.BuildPlayer(6);
            Enemy = PresetCharacters.BuildRecruit(1, teamId: 2); Enemy.Name = "Target enemy";
            Session.Setup(new() { GridWidth = 10, GridHeight = 8, AmbientLight = LightLevel.BrightLight, FixedInitiative = true,
                Party = { (Hero, new PF2eVec(2, 2)) }, Enemies = { (Enemy, new PF2eVec(3, 2)) } });
            Session.Run(() =>
            {
                Hero.Features.GrantFeature(new OrcFerocityFeature());
                Enemy.Health.GrantTempHP(1000);
            });
            Session.ReactionPromptHandler = view => { Prompts.Add(view); return Task.FromResult(true); };
        }

        public int Wounded => Hero.Conditions.GetConditionValue(ConditionDatabase.Instance.Wounded);

        public void Dispose() => Session.Teardown();
    }

    [Test]
    public async Task PersistentDamageAtTurnEndRaisesTheFerocityPrompt()
    {
        using var board = new Board();
        var hold = new TaskCompletionSource<bool>();
        var enemyTurn = new TaskCompletionSource<bool>(TaskCreationOptions.RunContinuationsAsynchronously);
        board.Session.SetPresenter(async evt =>
        {
            if (evt.Type != BattleEventType.TurnStarted || evt.Source != board.Enemy) return;
            enemyTurn.TrySetResult(true);
            await hold.Task;
        });
        board.Session.PlayerTurnStarted += actor => { if (actor == board.Hero) board.Session.RequestEndPlayerTurn(); };
        board.Session.Run(() =>
        {
            board.Hero.Conditions.ApplyPersistentDamage(new DiceFormula(0, 0, board.Hero.Health.CurrentHP + 5), DamageType.Fire);
            board.Runtime.Random.EnqueueD20(1);
        });

        var loop = board.Session.RunAsync();
        try
        {
            Assert.That(await enemyTurn.Task.WaitAsync(TimeSpan.FromSeconds(10)), Is.True);
            var prompt = board.Prompts.Single();
            Assert.That(prompt.ReactionName, Is.EqualTo(OrcFerocity));
            Assert.That(prompt.Title, Is.EqualTo(OrcFerocity + "?"));
            Assert.That(prompt.AcceptLabel, Is.EqualTo("Use"));
            Assert.That(prompt.Description, Is.Empty, "no shield text on a Ferocity prompt");
            Assert.That(prompt.Figures, Is.Empty);
            Assert.That(prompt.Trigger, Is.Empty, "persistent damage is no hit");
            Assert.That(board.Hero.Health.CurrentHP, Is.EqualTo(1));
            Assert.That(board.Wounded, Is.EqualTo(1));
        }
        finally { board.Runtime.Cancel(); await loop.WaitAsync(TimeSpan.FromSeconds(5)); }
    }

    [Test]
    public async Task ShieldBlockThenFerocityOnOneBlow()
    {
        using var board = new Board();
        using var entered = board.Runtime.Enter();
        board.Runtime.World.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { board.Hero, board.Enemy });
        board.Session.SetPresenter(_ => Task.CompletedTask);
        if (!board.Hero.Features.HasFeature<ShieldBlockFeature>()) board.Hero.Features.GrantFeature(new ShieldBlockFeature());
        Assert.That(await board.Session.PlayerActions.ExecuteRaiseShield(board.Hero), Is.EqualTo(ActionExecutionResult.Completed));
        board.Hero.Actions.GrantBonusReaction(BonusReactionType.ShieldBlock);
        int shieldHp = board.Hero.Equipment.Shield.CurrentShieldHP;

        var blow = new DamageResult
        {
            TotalDamage = board.Hero.Health.CurrentHP + 20, DamageType = DamageType.Slashing, UsedAttackRoll = true,
            Cause = DamageCause.Strike,
        };
        await ReactionEvents.DeliverDamage(board.Enemy, board.Hero, blow);

        Assert.That(board.Prompts.Select(prompt => prompt.ReactionName), Is.EqualTo(new[] { "Shield Block", OrcFerocity }),
            "the block first, then Ferocity against the damage left");
        Assert.That(board.Prompts[0].AcceptLabel, Is.EqualTo("Block"));
        Assert.That(board.Prompts[1].AcceptLabel, Is.EqualTo("Use"));
        Assert.That(board.Prompts[1].Figures, Is.Empty);
        Assert.That(board.Prompts[1].Trigger, Does.Contain(board.Hero.Name), "a hit names its target");
        Assert.That(board.Hero.Equipment.Shield.CurrentShieldHP, Is.LessThan(shieldHp), "the shield blocked");
        Assert.That(board.Hero.Health.CurrentHP, Is.EqualTo(1));
        Assert.That(board.Wounded, Is.EqualTo(1));
    }
}
