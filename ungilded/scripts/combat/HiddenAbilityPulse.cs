using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.RuleEvents.Features;

namespace Ungilded.Combat;

/// <summary>A creature ability that fires without being named (Vicious Bite): the "Abilities" row on
/// the card that shows the creature pulses as the hit lands. The row's text does not change.</summary>
public partial class HiddenAbilityPulse : Node
{
    /// <summary>The knowledge row a hidden ability pulses.</summary>
    private const string AbilitiesRow = "Abilities";

    [Export] public UnitCardProjector Cards { get; set; } = null!;
    [Export] public EncounterOwner Encounter { get; set; } = null!;

    /// <summary>The creature whose ability fired, and the creature its strike hit.</summary>
    private readonly Dictionary<ICharacter, ICharacter?> _fired = new();

    /// <summary>Raised with the creature each time its card's Abilities row pulses.</summary>
    public event Action<ICharacter>? Pulsed;

    /// <summary>Pulses shown since the scene was made.</summary>
    public int PulseCount { get; private set; }

    /// <summary>The engine event is static: subscribe per encounter, release in <see cref="Unwatch"/>.</summary>
    public void Watch()
    {
        ViciousBiteFeature.OnTriggered -= OnTriggered;
        ViciousBiteFeature.OnTriggered += OnTriggered;
    }

    public void Unwatch()
    {
        ViciousBiteFeature.OnTriggered -= OnTriggered;
        _fired.Clear();
    }

    /// <summary>The rules fire before the bite is shown; the pulse waits for that strike's roll on the
    /// board (same attacker, same target) and runs through the attack and the damage.</summary>
    private void OnTriggered(ICharacter owner, ICharacter target, ViciousBiteFeature feature)
    {
        if (Encounter.Session is { } session && session.Team2.Contains(owner)) _fired[owner] = target;
    }

    /// <summary>A flag whose strike never showed its roll does not wait for the creature's next attack.</summary>
    public void Forget(ICharacter owner) => _fired.Remove(owner);

    /// <summary>Pulse the row as <paramref name="evt"/> is about to play.</summary>
    public void BeforePresented(BattleEvent evt)
    {
        if (evt.Type == BattleEventType.TurnEnded && evt.Source != null) Forget(evt.Source);
        if (evt.Type != BattleEventType.AttackRolled || evt.Source == null
            || !_fired.TryGetValue(evt.Source, out var bitten)
            || bitten != null && !ReferenceEquals(bitten, evt.Target)) return;
        _fired.Remove(evt.Source);
        if (!Cards.PulseKnowledgeRow(evt.Source, AbilitiesRow)) return;
        PulseCount++;
        Pulsed?.Invoke(evt.Source);
    }
}
