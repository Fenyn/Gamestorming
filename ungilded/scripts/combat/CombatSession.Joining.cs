using System;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>Creatures that join the fight after it began: a split jelly's other half, a dullahan's steed.</summary>
public sealed partial class CombatSession
{
    /// <summary>A creature is new on the board and needs its token.</summary>
    public event Action<ICharacter>? CombatantJoined;

    private void OnCombatantJoined(ICharacter newcomer, ICharacter bringer)
    {
        if (_team1.Contains(bringer))
        {
            _team1.Add(newcomer);
            _allies.Add(newcomer);
            _aiControlled.Add(newcomer);
        }
        else
        {
            _team2.Add(newcomer);
            Letters.Add(newcomer);
        }
        SubscribeCharacter(newcomer);
        CombatantJoined?.Invoke(newcomer);
    }
}
