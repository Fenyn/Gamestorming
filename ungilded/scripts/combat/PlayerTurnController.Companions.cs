using System;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// Directing a commanded companion. A command hands the menu to the creature: Move, Strike and its
/// other commands then act as that creature and spend its actions. The menu returns to the turn's
/// owner when the creature has no actions left, cannot act, or the player picks "Back to".
/// </summary>
public sealed partial class PlayerTurnController
{
    /// <summary>The creature whose turn it is. <see cref="_current"/> is the creature the menu commands.</summary>
    private ICharacter? _turnOwner;
    private bool _controlPending;
    private ICharacter? _controlTarget;

    /// <summary>The creature the menu commands: the turn's owner or a companion it directs.</summary>
    public ICharacter? ActingCreature => _current;

    /// <summary>True while the menu commands a companion instead of the turn's owner.</summary>
    public bool DirectingCompanion => _current != null && _turnOwner != null && !ReferenceEquals(_current, _turnOwner);

    /// <summary>The menu now commands another creature.</summary>
    public event Action<ICharacter>? ActingCreatureChanged;

    private void OnCompanionControlChanged(ICharacter? creature)
    {
        _controlPending = true;
        _controlTarget = creature;
    }

    private void ResetControl(ICharacter? owner)
    {
        Ungilded.Rules.EidolonLink.MarkActing(owner ?? _turnOwner, owner);
        _turnOwner = owner;
        _controlPending = false;
        _controlTarget = null;
    }

    /// <summary>Apply the hand-off the last action asked for, then hand the menu back if the companion is spent.</summary>
    private void SettleControl()
    {
        if (_controlPending)
        {
            var target = _controlTarget;
            _controlPending = false;
            _controlTarget = null;
            SetActing(target != null && CanAct(target) ? target : _turnOwner);
        }
        if (Ungilded.Rules.EidolonLink.TakeHandOff(_turnOwner) is { } next) SetActing(CanAct(next) ? next : _turnOwner);
        if (DirectingCompanion && (!CanAct(_current!) || (_current!.Actions?.TotalActionsRemaining ?? 0) <= 0))
            SetActing(_turnOwner);
    }

    private void SetActing(ICharacter? creature)
    {
        if (creature == null || ReferenceEquals(creature, _current)) return;
        _current = creature;
        Ungilded.Rules.EidolonLink.MarkActing(_turnOwner, creature);
        ActingCreatureChanged?.Invoke(creature);
    }
}
