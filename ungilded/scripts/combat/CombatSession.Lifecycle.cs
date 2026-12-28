using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.ExceptionServices;
using PF2e.Actions.SkillActions;
using PF2e.Core;
using PF2e.Events;

namespace Ungilded.Combat;

public sealed partial class CombatSession
{
    private bool _tearingDown;

    /// <summary>Release every owned subscription, then report any cleanup failures.</summary>
    public void Teardown()
    {
        if (_tearingDown) return;
        _tearingDown = true;
        var errors = new List<Exception>();
        void Clean(Action action)
        {
            try { action(); }
            catch (Exception error) { errors.Add(error); }
        }

        using var binding = _runtime?.EnterForCleanup();
        try
        {
            Clean(() => _runtime?.Cancel());
            Clean(() => TeardownCore(Clean));
        }
        finally
        {
            var scope = _scope;
            _scope = null;
            Clean(() => scope?.Dispose());
            Clean(Letters.Restore);
            _tearingDown = false;
        }
        if (errors.Count == 1) ExceptionDispatchInfo.Capture(errors[0]).Throw();
        if (errors.Count > 1) throw new AggregateException(errors);
    }

    private void TeardownCore(Action<Action> clean)
    {
        PlayerTurnActive = false;
        clean(() => _playerTurnTcs?.TrySetResult(PlayerTurnResolution.EndTurn));
        if (_turnManager != null)
        {
            _turnManager.OnRoundStart -= NoteRound;
            _turnManager.OnTurnStart -= HandleTurnStart;
            _turnManager.OnActionsRegained -= HandleActionsRegained;
            _turnManager.OnTurnResumed -= HandleTurnResumed;
            foreach (var c in _team1.ToArray()) clean(() => UnsubscribeCharacter(c, clean));
            foreach (var c in _team2.ToArray()) clean(() => UnsubscribeCharacter(c, clean));
            if (_turnManager.IsEncounterActive) clean(_turnManager.EndEncounter);
        }

        clean(() => _runner?.ClearPending());
        if (_runtime != null) _runtime.Events.KnowledgeResolved -= OnKnowledgeResolved;
        if (_runtime != null) _runtime.Events.StrikeResolved -= OnStrikeResolved;
        if (_runtime != null) _runtime.Events.CombatantJoined -= OnCombatantJoined;
        if (_runtime != null) Tutorial?.Unbind(_runtime);
        if (_runtime != null) UnsubscribeChoices(_runtime.Choices);
        clean(ClearPresentationQueues);
        foreach (var link in _eidolons.ToArray()) clean(link.Dispose);
        _eidolons.Clear();
        clean(ReleaseFamiliars);
        clean(ReleaseMounts);
    }

    private void UnsubscribeCharacter(ICharacter c, Action<Action> clean)
    {
        if (_classBindings.Remove(c, out var binding)) clean(binding.Dispose);
        if (_featBindings.Remove(c, out var featBinding)) clean(featBinding.Dispose);
        if (c.Health != null) c.Health.OnDeath -= RemoveCombatant;
        clean(() => _runner?.Unwatch(c));
        clean(() => c.Health?.UnsubscribeFromTurnEvents(_turnManager));
        clean(() => c.Equipment?.Shield?.UnsubscribeFromTurnEvents(_turnManager));
        clean(() => c.Conditions?.UnsubscribeFromTurnEvents(_turnManager));
        clean(() => c.CooldownTracker?.UnsubscribeFromTurnEvents());
        // Keep the character's permanent condition wiring between encounters.
        clean(() => c.Health?.DyingSystem?.UnsubscribeFromTurnEvents(_turnManager));
    }
}
