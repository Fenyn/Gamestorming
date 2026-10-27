using PF2e.Actions;
using PF2e.Core;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using PF2e.TurnManagement;
using PF2e.Utilities;

namespace Ungilded.Dev;

public partial class EncounterLifecycleSpike
{
    /// <summary>The host runtime owns its forced-movement grid, Step rule, push routing and feature
    /// slots. Another runtime cannot see or clear them; character grants outlive the host.</summary>
    private void CheckHostPolicyAndFeatureState()
    {
        var scope = CreateScope();
        using var other = new EncounterRuntime(11);
        try
        {
            var policy = scope.Runtime.MovementPolicy;
            var hostGrid = policy.Grid;
            Check("host scope owns its grid, Step rule and push routing", hostGrid != null
                && policy.ValidateStep != null && policy.RoutesPushRiders && StrikeRiderBase.OnPushRequested != null);

            var shooter = ArmedTarget(1);
            var target = ArmedTarget(2);
            object hostFist;
            using (scope.Runtime.Enter())
            {
                target.Features = new FeatureHolder();
                target.Features.Initialize(target);
                AssistingShotFeature.Arm(target, shooter, 1);
                target.Features.GrantFeature(new RockRunnerFeature());
                hostFist = WeaponAttackCalculator.DefaultUnarmedInstance;
            }

            bool otherSees;
            using (other.Enter())
            {
                var otherPolicy = other.MovementPolicy;
                otherSees = ReferenceEquals(otherPolicy.Grid, hostGrid) || otherPolicy.ValidateStep != null
                    || otherPolicy.RoutesPushRiders || AssistingShotFeature.ActiveCount != 0
                    || ReferenceEquals(WeaponAttackCalculator.DefaultUnarmedInstance, hostFist);
                otherPolicy.UninstallForcedMovement();
                otherPolicy.Grid = null!;
                otherPolicy.ValidateStep = null!;
                AssistingShotFeature.Arm(shooter, target, 2);
            }
            CombatManager.ClearFeatureState(other);
            Check("another runtime cannot see the host policy or feature slots", !otherSees);
            bool hostKeeps;
            using (scope.Runtime.Enter())
                hostKeeps = ReferenceEquals(policy.Grid, hostGrid) && policy.ValidateStep != null
                    && policy.RoutesPushRiders && StrikeRiderBase.OnPushRequested != null
                    && AssistingShotFeature.ActiveCount == 1 && ReferenceEquals(WeaponAttackCalculator.DefaultUnarmedInstance, hostFist);
            Check("another runtime cannot clear the host policy or feature slots", hostKeeps);

            scope.Dispose();
            Check("host disposal releases its policy and feature slots", !ReferenceEquals(policy.Grid, hostGrid)
                && !policy.RoutesPushRiders && StrikeRiderBase.OnPushRequested == null
                && scope.Runtime.FeatureState.SlotCount == 0 && Released(scope));
            Check("character grants outlive the host encounter", RockRunnerFeature.IsActive(target));
        }
        finally { scope.Dispose(); }
    }
}
