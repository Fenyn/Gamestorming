using System;
using System.Threading.Tasks;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// Autobattle: the AI plays one hero's turns and decides its reactions until the player stops it. It
/// starts and stops during that hero's own turn too. Starting waits for the action under way; stopping
/// lets the AI finish its current action, and the player takes the actions left.
/// </summary>
public sealed partial class CombatSession
{
    /// <summary>A hero joined or left autobattle, or the AI started or finished playing its turn.</summary>
    public event Action? AutobattleChanged;

    /// <summary>The hero whose turn the AI is playing because of autobattle, else null. It stays set
    /// after a stop until the AI's current action ends.</summary>
    public ICharacter? AutobattleActor { get; private set; }

    /// <summary>True for a hero the player may command and has left to the AI. False for guests.</summary>
    public bool IsAutobattling(ICharacter character)
        => _commandable.Contains(character) && _aiControlled.Contains(character);

    /// <summary>Every AI plan asks this before its next action.</summary>
    private bool AiPlanStopped()
        => _runtime!.Cancellation.IsCancellationRequested || _pendingResult != BattleResult.InProgress
           || _turnManager.EndTurnRequested || EngineTurnEnded()
           || AutobattleActor is { } hero && !IsAutobattling(hero);

    private async Task RunAutobattle(ICharacter hero)
    {
        AutobattleActor = hero;
        _aiActedTurn = hero;
        AutobattleChanged?.Invoke();
        try { await RunAiTurn(hero); }
        finally { AutobattleActor = null; }
        AutobattleChanged?.Invoke();
    }
}
