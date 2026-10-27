using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Freeplay;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckRemainingFighterCommands()
    {
        using (var arena = new Arena())
        {
            arena.Target.Health.GrantTempHP(1000);
            arena.Actor.Equipment.StowShield(arena.Actor);
            arena.Actor.Equipment.MainHandWeapon.WeaponDef.DamageType = DamageType.Piercing;
            arena.Actor.Features.GrantFeature(FreeplayOptions.Find("revealing-stab-fighter").Factory());
            arena.Grid.MoveCreature(arena.Target, new PF2eVec(2, 1));
            var weapon = arena.Actor.Equipment.MainHandWeapon;
            arena.Runtime.Random.EnqueueD20(20);
            Check("Revealing Stab completes through catalog", await arena.Executor.ExecuteSkillAction(arena.Actor, "revealing-stab", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Revealing Stab spends two actions and lodges its weapon", arena.Actor.Actions.TotalActionsRemaining == 1
                && arena.Actor.Equipment.MainHandWeapon == null && arena.Runtime.Weapons.Released.Single().Weapon == weapon);
            arena.Actor.Actions.RefillActions();
            Check("first removal Interact completes through catalog", await arena.Executor.ExecuteSkillAction(arena.Actor, "remove-lodged-weapon", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("first removal leaves weapon lodged", arena.Runtime.Weapons.Released.Single().LodgedIn == arena.Target);
            Check("second removal Interact completes through catalog", await arena.Executor.ExecuteSkillAction(arena.Actor, "remove-lodged-weapon", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("removal recovers the weapon and spends two Interacts", arena.Actor.Equipment.MainHandWeapon == weapon
                && arena.Runtime.Weapons.Released.Count == 0 && arena.Actor.Actions.TotalActionsRemaining == 1);
        }
        using (var arena = new Arena())
        {
            arena.Target.Health.GrantTempHP(1000);
            arena.Actor.Equipment.StowShield(arena.Actor);
            arena.Actor.Equipment.MainHandWeapon.WeaponDef.ThrownRangeFeet = 10;
            arena.Actor.Equipment.MainHandWeapon.WeaponDef.DamageType = DamageType.Slashing;
            arena.Actor.Features.GrantFeature(FreeplayOptions.Find("ricochet-stance-fighter").Factory());
            var weapon = arena.Actor.Equipment.MainHandWeapon;
            Check("Ricochet Stance completes through catalog", await arena.Executor.ExecuteSelfSkill(arena.Actor, "ricochet-stance") == ActionExecutionResult.Completed);
            arena.Runtime.Random.EnqueueD20(20);
            Check("Throw Weapon completes through catalog", await arena.Executor.ExecuteSkillAction(arena.Actor, "throw-weapon", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Ricochet returns the original weapon without another action", arena.Actor.Equipment.MainHandWeapon == weapon
                && arena.Actor.Actions.TotalActionsRemaining == 1 && arena.Runtime.Weapons.Released.Count == 0);
            arena.Actor.Actions.RefillActions();
            arena.Grid.MoveCreature(arena.Target, new PF2eVec(8, 1));
            arena.Runtime.Random.EnqueueD20(20);
            Check("distant throw completes", await arena.Executor.ExecuteSkillAction(arena.Actor, "throw-weapon", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            var dropped = arena.Runtime.Weapons.Released.Single();
            Check("distant throw lands one increment back", dropped.Position == new PF2eVec(6, 1));
            arena.Grid.MoveCreature(arena.Actor, dropped.Position);
            Check("ground weapon pickup completes through catalog", await arena.Executor.ExecuteSelfSkill(arena.Actor, "pick-up-released-weapon") == ActionExecutionResult.Completed);
            Check("ground pickup restores the same weapon", arena.Actor.Equipment.MainHandWeapon == weapon);
        }
        using (var arena = new Arena())
        {
            var training = FreeplayOptions.All.Where(o => o.Id.StartsWith("advanced-weapon-training-")).ToArray();
            Check("Advanced Weapon Training has every weapon group", training.Length == Enum.GetValues<WeaponGroup>().Length);
            var selected = FreeplayOptions.Find("advanced-weapon-training-sword-fighter");
            arena.Actor.Features.GrantFeature(selected.Factory());
            var advanced = new WeaponInstance(new WeaponDefinition { Category = WeaponCategory.Advanced, Group = WeaponGroup.Sword });
            Check("selected advanced weapon uses martial group proficiency", WeaponAttackCalculator.ResolveWeaponProficiency(arena.Actor.Stats.CharacterClass, 6, advanced,
                chosenGroup: WeaponGroup.Sword, features: arena.Actor.Features) == arena.Actor.Stats.CharacterClass.GetWeaponProficiency(WeaponCategory.Martial, 6, WeaponGroup.Sword, WeaponGroup.Sword));
        }
        using (var arena = new Arena())
        {
            arena.Actor.Equipment.StowShield(arena.Actor);
            arena.Grid.MoveCreature(arena.Target, new PF2eVec(2, 1));
            arena.Target.Equipment.StowShield(arena.Target);
            arena.Target.Equipment.DrawOffHand(new WeaponDefinition { ItemName = "Selected dagger" });
            arena.Actor.Skills.SetProficiency(Skill.Athletics, ProficiencyLevel.Trained);
            var main = arena.Target.Equipment.MainHandWeapon; var off = arena.Target.Equipment.OffHandWeapon;
            Func<ICharacter, string, System.Collections.Generic.IReadOnlyList<WeaponInstance>, Task<WeaponInstance>> choose = (_, _, _) => Task.FromResult(off);
            arena.Runtime.Choices.WeaponRequested += choose;
            try
            {
                arena.Runtime.Random.EnqueueD20(20);
                Check("Disarm accepts an explicit off-hand choice through catalog", await arena.Executor.ExecuteSkillAction(arena.Actor, "disarm", arena.Target.GridPosition) == ActionExecutionResult.Completed);
                Check("Disarm preserves the unselected main-hand weapon", arena.Target.Equipment.MainHandWeapon == main && arena.Target.Equipment.OffHandWeapon == null);
            }
            finally { arena.Runtime.Choices.WeaponRequested -= choose; arena.Runtime.RecoverDroppedItems(arena.Target); }
        }
    }
}
