using System;
using System.Collections.Generic;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.TurnManagement;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class EncounterLifecycleSpike
{
    private const string OwnedStance = "lifecycle-stance";

    /// <summary>The host runtime's stance, aura, dropped-item, movement and feature state stay apart
    /// from another runtime's, and host disposal releases only its own.</summary>
    private void CheckOwnedStateTeardown()
    {
        if (ConditionDatabase.Instance?.Stance == null)
        {
            Check("stance data is loaded for owned-state checks", false);
            return;
        }

        var scope = CreateScope();
        using var other = new EncounterRuntime(7);
        var hostActor = ArmedTarget(1);
        var hostFoe = ArmedTarget(2);
        var otherActor = ArmedTarget(1);
        var otherFoe = ArmedTarget(2);
        int hostSteps = 0, otherSteps = 0, legacyClears = 0;
        Action<BeforeMoveEventArgs> hostHook = _ => hostSteps++;
        Action clearHook = () => legacyClears++;
        CombatManager.OnClearFeatureState += clearHook;
        TurnManager? otherTurns = null;
        try
        {
            using (scope.Runtime.Enter())
            {
                scope.Turns.StartEncounter(new List<ICharacter> { hostActor, hostFoe });
                scope.Runtime.Movement.OnBeforeMove += hostHook;
            }
            scope.Runtime.EnterStance(hostActor, OwnedStance);
            scope.Runtime.DropWeapon(hostActor, hostActor.Equipment!.MainHandWeapon);

            using (other.Enter())
            {
                var registry = new CombatantRegistry();
                other.World.Registry = registry;
                otherTurns = new TurnManager(other, registry);
                other.World.Turns = otherTurns;
                otherTurns.StartEncounter(new List<ICharacter> { otherActor, otherFoe });
                other.Movement.OnBeforeMove += _ => otherSteps++;
                other.EnterStance(otherActor, OwnedStance);
                other.DropWeapon(otherActor, otherActor.Equipment!.MainHandWeapon);
                other.Movement.FireBeforeMove(new BeforeMoveEventArgs(otherActor, new PF2eVec(0, 0), new PF2eVec(1, 0)));
                CombatManager.ClearFeatureState(other);
            }
            scope.Runtime.Movement.FireBeforeMove(new BeforeMoveEventArgs(hostActor, new PF2eVec(0, 0), new PF2eVec(1, 0)));

            Check("calls inside the host runtime select the host runtime", scope.Runtime.Stances.IsTracking(hostActor) && scope.Runtime.DroppedItems.HasDroppedItems(hostActor)
                && scope.Runtime.Auras.IsTracking(hostActor));
            Check("another runtime keeps its own stance, aura and dropped-item state",
                other.Stances.IsTracking(otherActor) && !other.Stances.IsTracking(hostActor)
                && other.Auras.IsTracking(otherActor) && !other.Auras.IsTracking(hostActor)
                && other.DroppedItems.HasDroppedItems(otherActor) && !other.DroppedItems.HasDroppedItems(hostActor));
            Check("movement hooks hear only their own runtime", hostSteps == 1 && otherSteps == 1);
            Check("an owned runtime cannot clear static feature state", legacyClears == 0);

            using (other.Enter()) scope.Dispose();

            Check("host disposal under another runtime releases host stances and auras",
                scope.Runtime.Stances.TrackedCount == 0 && scope.Runtime.Auras.TrackedCount == 0
                && !Ungilded.Combat.StanceState.IsIn(hostActor, OwnedStance));
            Check("host disposal returns host dropped items", scope.Runtime.DroppedItems.Count == 0
                && hostActor.Equipment.MainHandWeapon != null);
            Check("host disposal leaves the other runtime's state", other.Stances.IsTracking(otherActor)
                && Ungilded.Combat.StanceState.IsIn(otherActor, OwnedStance) && other.Auras.IsTracking(otherActor)
                && other.DroppedItems.HasDroppedItems(otherActor) && otherActor.Equipment.MainHandWeapon == null);

            using (other.Enter())
                other.Movement.FireBeforeMove(new BeforeMoveEventArgs(otherActor, new PF2eVec(1, 0), new PF2eVec(2, 0)));
            Check("after host disposal the other runtime's moves reach only its own hooks", hostSteps == 1 && otherSteps == 2);

            using (other.Enter()) otherTurns.EndEncounter();
            Check("the other runtime's encounter end releases its own state", other.Stances.TrackedCount == 0
                && other.Auras.TrackedCount == 0 && other.DroppedItems.Count == 0 && otherActor.Equipment.MainHandWeapon != null);
            Check("owned teardown releases the host runtime's services", Released(scope));
        }
        finally
        {
            CombatManager.OnClearFeatureState -= clearHook;
            scope.Dispose();
        }
    }

    private static PF2eCharacter ArmedTarget(int teamId)
    {
        var target = MakeTarget();
        target.TeamId = teamId;
        var appendages = new AppendageTracker();
        target.Equipment = new EquipmentHolder(appendages, new ShieldManager(target, appendages), target.Modifiers);
        target.Equipment.DrawMainHand(new WeaponInstance(new WeaponDefinition
        {
            ItemId = "club", ItemName = "Club", Category = WeaponCategory.Simple, Group = WeaponGroup.Club,
            DamageDice = new DiceFormula(1, 6, 0), DamageType = DamageType.Bludgeoning,
            Hands = HandRequirement.OneHand, Traits = new TraitCollection(),
        }));
        return target;
    }
}
