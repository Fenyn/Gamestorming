using System.Threading;
using System.Threading.Tasks;
using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// Hero turns the engine AI plays, as it plays an enemy's, because a condition takes the choice of actions from the
/// player:
///   confused.json: "Your targets are determined randomly by the GM", and "the GM can have you use other actions to
///   facilitate attack";
///   fleeing.json: "you must spend each of your actions trying to escape the source of the fleeing condition as
///   expediently as possible".
/// When the condition ends mid-turn (confusion's DC 11 flat check, a fear that runs out), the player takes the actions
/// left. A hero that gains it during its own turn hands the actions left to the AI, and a change from one condition
/// to the other mid-turn gets a new plan.
/// </summary>
public sealed partial class CombatSession
{
    /// <summary>The condition an engine-played turn follows. Fleeing comes first, as in Core's strategy choice.</summary>
    private enum EngineRule { None, Fleeing, Confused }

    /// <summary>The hero whose turn the AI is playing now because of <see cref="EnginePlays"/>, and the rule its plan
    /// was made under.</summary>
    private ICharacter? _engineTurn;
    private EngineRule _engineRule;

    /// <summary>The hero the AI played part of this turn for. That turn cannot Delay any more.</summary>
    private ICharacter? _aiActedTurn;

    private static EngineRule RuleOf(ICharacter character)
        => FleeingRules.IsFleeing(character) ? EngineRule.Fleeing
            : ConfusedRules.IsConfused(character) ? EngineRule.Confused : EngineRule.None;

    /// <summary>True while a condition gives the creature's actions to the engine: confused or fleeing.</summary>
    internal static bool EnginePlays(ICharacter character) => RuleOf(character) != EngineRule.None;

    /// <summary>A team-1 party member the player commands, whatever its conditions.</summary>
    private bool CommandedByPlayer(ICharacter character)
        => character.TeamId == 1 && !_aiControlled.Contains(character);

    private async Task<PlayerTurnResolution> RunHeroTurn(ICharacter hero, CancellationToken cancellationToken)
    {
        while (true)
        {
            if (IsAutobattling(hero))
            {
                await RunAutobattle(hero);
                if (!StillActing(hero)) return PlayerTurnResolution.EndTurn;
                continue;
            }
            if (EnginePlays(hero))
            {
                await RunEngineTurns(hero);
                if (!TakesControlBack(hero)) return PlayerTurnResolution.EndTurn;
            }

            var resolution = await RunPlayerTurn(hero, cancellationToken);
            if (resolution != PlayerTurnResolution.HandOffToAi || _pendingResult != BattleResult.InProgress) return resolution;
        }
    }

    /// <summary>The engine plays the hero's actions. When the rule changes mid-turn (fleeing ends while the hero is
    /// still confused, or a confused hero starts fleeing), the AI makes a new plan for the actions left.</summary>
    private async Task RunEngineTurns(ICharacter hero)
    {
        while (true)
        {
            var rule = RuleOf(hero);
            _engineTurn = hero;
            _engineRule = rule;
            _aiActedTurn = hero;
            try { await RunAiTurn(hero); }
            finally { _engineTurn = null; }
            var now = RuleOf(hero);
            if (now == EngineRule.None || now == rule || !StillActing(hero)) return;
        }
    }

    /// <summary>The AI plan stops before its next action once its rule no longer holds.</summary>
    private bool EngineTurnEnded()
        => _engineTurn is { } hero && CommandedByPlayer(hero) && RuleOf(hero) != _engineRule;

    /// <summary>The hero's turn is still running with actions left.</summary>
    private bool StillActing(ICharacter hero)
        => _pendingResult == BattleResult.InProgress && !_finished && !_removed.Contains(hero)
           && hero.Health?.IsAlive == true && CommandedByPlayer(hero) && !_turnManager.EndTurnRequested
           && ReferenceEquals(CurrentActor, hero) && (hero.Actions?.TotalActionsRemaining ?? 0) > 0;

    private bool TakesControlBack(ICharacter hero) => StillActing(hero) && IsPlayerControlled(hero);

    /// <summary>A hero that becomes confused or fleeing, or joins autobattle, during its own turn hands the
    /// actions left to the AI once no action is under way.</summary>
    private void HandOffToAiIfDue()
    {
        if (_playerActionDepth == 0 && PlayerTurnActive && CurrentActor is { } hero && (EnginePlays(hero) || IsAutobattling(hero)))
            _playerTurnTcs?.TrySetResult(PlayerTurnResolution.HandOffToAi);
    }
}
