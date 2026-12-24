using System.Collections.Generic;
using System.Linq;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// <see cref="CombatSetup.PlayOutDownedRounds"/>. When every party member and every foe is down (Core's Draw), the fight
/// goes on while a party member is dying or has persistent damage (<see cref="EncounterOutcome.DownedRoundsGoOn"/>): each
/// dying hero rolls its recovery check at the start of its turn (DyingSystem) and persistent damage ticks at turn ends.
/// No one can act, so every turn passes with no input. Then the fight is a loss when every party member is dead or stone
/// for good and a win when one survived; the host gets the survivors up.
/// </summary>
public sealed partial class CombatSession
{
    /// <summary>The party side for the loss check: team 1 without allies outside the party.</summary>
    private bool IsPartyMember(ICharacter c) => _team1.Contains(c) && !_allies.Contains(c);

    private bool IsRemovedCombatant(ICharacter c) => _removed.Contains(c);

    private BattleResult PlayOutDowned(BattleResult result, IEnumerable<ICharacter> everyone)
    {
        if (result != BattleResult.Draw) return result;
        if (EncounterOutcome.DownedRoundsGoOn(everyone.Where(c => c.TeamId == 1), IsPartyMember, IsRemovedCombatant))
            return BattleResult.InProgress;
        return _team1.Where(IsPartyMember).All(c => c.Health?.IsDead == true || PetrifiedRules.IsPermanent(c)) ? BattleResult.Team2Wins : BattleResult.Team1Wins;
    }

    /// <summary>unconscious.json and petrified.json "You can't act": the turn passes as a dying creature's does, with no menu
    /// and no plan.</summary>
    private bool PassesUnconsciousTurn(ICharacter current)
        => PetrifiedRules.IsPetrified(current) || _playOutDownedRounds && current.Conditions?.HasCondition(Condition.Unconscious) == true;

    /// <summary>The heroes left standing coat their petrified friends with a fallen basilisk's blood.</summary>
    private void RestoreWithFreshBlood()
    {
        var everyone = _team1.Concat(_team2).ToList();
        foreach (var hero in BasiliskBloodRules.Restore(everyone.Where(c => c.TeamId != 1), everyone.Where(IsPartyMember)))
            NarrationLogged?.Invoke(hero, $"Basilisk blood turns {hero.Name} back to flesh.");
    }
}
