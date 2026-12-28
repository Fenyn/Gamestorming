using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>The session answers its runtime's choice points: feat destinations and targets, weapon and
/// loadout picks, effect and follow-up decisions, and the feat movement the board presents.</summary>
public sealed partial class CombatSession
{
    private void SubscribeChoices(EncounterChoices choices)
    {
        SubscribeReadyChoices();
        choices.DestinationRequested += RequestFighterFeatDestination;
        choices.TargetRequested += RequestFighterFeatTarget;
        choices.CreatureSubsetRequested += ChooseCreatureSubset;
        choices.BladeBrakeDecisionRequested += DecideBladeBrake;
        choices.FollowUpRequested += DecideFeatFollowUp;
        choices.TripWeaponReleaseRequested += DecideTripWeaponRelease;
        choices.EffectRequested += DecideFeatEffect;
        choices.WeaponRequested += ChooseFeatWeapon;
        choices.ItemRequested += ChooseRogueItem;
        choices.OptionRequested += ChooseRogueOption;
        choices.StrikeMovementPerformed += QueueRogueMovement;
        choices.LoadoutRequested += ChooseFeatLoadout;
        choices.MovementModeRequested += ChooseFeatMovementMode;
        choices.StrikeStepPerformed += QueueFeatStep;
        choices.AggressiveBlockMoveRequested += DecideAggressiveBlockMove;
        choices.BarTheWayRequested += DecideBarTheWay;
        choices.AssuranceRequested += DecideAssurance;
        choices.DebilitationChoice += ChooseDebilitation;
    }

    private void UnsubscribeChoices(EncounterChoices choices)
    {
        UnsubscribeReadyChoices();
        choices.DestinationRequested -= RequestFighterFeatDestination;
        choices.TargetRequested -= RequestFighterFeatTarget;
        choices.CreatureSubsetRequested -= ChooseCreatureSubset;
        choices.BladeBrakeDecisionRequested -= DecideBladeBrake;
        choices.FollowUpRequested -= DecideFeatFollowUp;
        choices.TripWeaponReleaseRequested -= DecideTripWeaponRelease;
        choices.EffectRequested -= DecideFeatEffect;
        choices.WeaponRequested -= ChooseFeatWeapon;
        choices.ItemRequested -= ChooseRogueItem;
        choices.OptionRequested -= ChooseRogueOption;
        choices.StrikeMovementPerformed -= QueueRogueMovement;
        choices.LoadoutRequested -= ChooseFeatLoadout;
        choices.MovementModeRequested -= ChooseFeatMovementMode;
        choices.StrikeStepPerformed -= QueueFeatStep;
        choices.AggressiveBlockMoveRequested -= DecideAggressiveBlockMove;
        choices.BarTheWayRequested -= DecideBarTheWay;
        choices.AssuranceRequested -= DecideAssurance;
        choices.DebilitationChoice -= ChooseDebilitation;
        choices.UtilityCastsInEncounter = null!;
    }
}
