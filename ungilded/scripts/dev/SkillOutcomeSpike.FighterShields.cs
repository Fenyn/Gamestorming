using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.Import;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckLevelOneSharedFighterCommands()
    {
        using (var arena = new Arena())
        {
            arena.Target.Health.GrantTempHP(1000); arena.Grid.MoveCreature(arena.Target, new PF2eVec(2, 1));
            var actor = arena.Actor; var shield = actor.Equipment.EquippedShield;
            shield.SetWeaponAttachment(new WeaponInstance(GameDataLoader.FindEquipment("shield-boss").ToWeaponDefinition()));
            actor.Features.GrantFeature(FreeplayOptions.Find("agile-shield-grip-fighter").Factory());
            actor.Features.GrantFeature(FreeplayOptions.Find("everstand-stance-fighter").Factory());
            foreach (string id in new[] { "agile-shield-grip-fighter", "everstand-stance-fighter", "combat-assessment-fighter" })
                Check($"{id}: unlockable at level one", FreeplayOptions.Find(id).Level == 1 && !FreeplayOptions.StarterUnlocks.Contains(id));
            Check("Agile Shield Grip completes through catalog", await arena.Executor.ExecuteSelfSkill(actor, "agile-shield-grip") == ActionExecutionResult.Completed);
            var attachment = shield.WeaponAttachment;
            Check("shield boss becomes d4 and agile", attachment.DamageDice.DieSize == 4 && attachment.IsAgile);
            actor.Combat.IncrementAttackCount(); PF2e.Data.StrikeContext resolved = null!;
            void Observe(ResolvedStrikeEvent strike) { if (strike.Attacker == actor) resolved = strike.Context; }
            arena.Runtime.Events.StrikeResolved += Observe;
            try
            {
                arena.Runtime.Random.EnqueueD20(20);
                Check("Shield Strike completes through catalog", await arena.Executor.ExecuteSkillAction(actor, "shield-strike", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            }
            finally { arena.Runtime.Events.StrikeResolved -= Observe; }
            Check("Shield Strike uses attachment instance and agile MAP", resolved?.Weapon == attachment && resolved.MAP == -4);
            actor.Actions.RefillActions(); actor.Combat.ResetTurnState();
            var main = actor.Equipment.MainHandWeapon;
            Check("Everstand refuses an occupied bracing hand", await arena.Executor.ExecuteSelfSkill(actor, "everstand-stance") == ActionExecutionResult.Rejected);
            Check("Release Weapon is a free command", await arena.Executor.ExecuteSelfSkill(actor, "release-weapon") == ActionExecutionResult.Completed && actor.Actions.TotalActionsRemaining == 3);
            Check("released weapon remains recoverable", arena.Runtime.Weapons.Released.Any(item => item.Weapon == main));
            Check("Everstand enters through catalog", await arena.Executor.ExecuteSelfSkill(actor, "everstand-stance") == ActionExecutionResult.Completed);
            Check("Everstand occupies two hands and changes d4 to d6", !actor.Appendages.HasFreeHand && attachment.DamageDice.DieSize == 6 && !attachment.IsAgile);
            Check("Everstand increases only block Hardness", ShieldWeaponRules.GetBlockHardness(actor) == shield.Hardness + 2);
            Check("Release Shield Grip ends the stance for free", await arena.Executor.ExecuteSelfSkill(actor, "release-shield-grip") == ActionExecutionResult.Completed
                && actor.Actions.TotalActionsRemaining == 2 && !ShieldWeaponRules.EverstandActive(actor));
            Check("released primary can be picked up after freeing the hand", await arena.Executor.ExecuteSelfSkill(actor, "pick-up-released-weapon") == ActionExecutionResult.Completed
                && actor.Equipment.MainHandWeapon == main);
        }
        using (var arena = new Arena())
        {
            arena.Target.Health.GrantTempHP(1000); arena.Grid.MoveCreature(arena.Target, new PF2eVec(2, 1));
            arena.Actor.Features.GrantFeature(FreeplayOptions.Find("combat-assessment-fighter").Factory());
            int knowledge = 0;
            void Observe(RecallKnowledgeOutcome outcome) { if (outcome.Actor == arena.Actor && outcome.Target == arena.Target) knowledge++; }
            arena.Runtime.Events.RecallKnowledgeResolved += Observe;
            try
            {
                arena.Actor.Actions.TryConsumeActions(2); arena.Runtime.Random.EnqueueD20(20, 20);
                Check("Combat Assessment completes on the last action", await arena.Executor.ExecuteSkillAction(arena.Actor, "combat-assessment", arena.Target.GridPosition) == ActionExecutionResult.Completed);
                Check("Combat Assessment reports native knowledge with no extra action", knowledge == 1 && arena.Actor.Actions.TotalActionsRemaining == 0 && arena.Actor.Combat.AttacksMadeThisTurn == 1);
                Check("Combat Assessment applies its one-day immunity", TemporaryImmunityRules.IsImmune(arena.Target, CombatAssessmentAction.ImmunityId));
            }
            finally { arena.Runtime.Events.RecallKnowledgeResolved -= Observe; }
        }
        CheckShieldAttachmentBuilds();
    }

    private void CheckShieldAttachmentBuilds()
    {
        var progress = new FreeplayProgress(); var roster = FreeplayRoster.Find("player");
        var build = new FreeplayBuild { HeroId = "player", Weapon = "longsword", OffHand = "shield-boss",
            Picks = new() { new FreeplayPick(1, FreeplayOptions.Class, "agile-shield-grip-fighter") } };
        var actor = PresetCharacters.BuildFreeplay(build, 1);
        Check("shield attachment blueprint initially locked", !FreeplayEquipmentChoices.For(roster, FreeplayEquipmentSlot.OffHand, actor, progress).Single(choice => choice.Id == "shield-boss").CanEquip);
        progress.Blueprints.Add("shield-boss");
        Check("unlocked shield attachment can equip", FreeplayEquipmentChoices.For(roster, FreeplayEquipmentSlot.OffHand, actor, progress).Single(choice => choice.Id == "shield-boss").CanEquip);
        Check("attachments are excluded from primary weapon selection", !FreeplayEquipmentChoices.For(roster, FreeplayEquipmentSlot.Weapon, actor, progress).Any(choice => FreeplayEquipment.IsShieldAttachment(choice.Id)));
        Check("attachment build preserves its main weapon and shield", actor.Equipment.MainHandWeapon.WeaponDef.BaseWeaponId == "longsword"
            && actor.Equipment.OffHandWeapon == null && actor.Equipment.EquippedShield.WeaponAttachment.WeaponDef.BaseWeaponId == "shield-boss");
        var shield = actor.Equipment.EquippedShield;
        shield.AgileGrip = true; shield.WeaponAttachment.PotencyBonus = 1; shield.WeaponAttachment.Striking = StrikingRuneLevel.Striking;
        shield.TakeDamage(2); var snapshot = FreeplayResources.Capture(actor);
        var rebuilt = PresetCharacters.BuildFreeplay(build, 1); snapshot.Restore(rebuilt);
        var restored = rebuilt.Equipment.EquippedShield;
        Check("shield grip, damage and runes survive a resource rebuild", restored.AgileGrip && restored.CurrentHP == shield.CurrentHP
            && restored.WeaponAttachment.PotencyBonus == 1 && restored.WeaponAttachment.Striking == StrikingRuneLevel.Striking
            && restored.WeaponAttachment.DamageDice.DieSize == 4 && restored.WeaponAttachment.IsAgile);
        var main = actor.Equipment.MainHandWeapon; FreeplayEquipment.Equip(actor, "shield-spikes");
        Check("expedition attachment equip preserves the main weapon and shield HP", actor.Equipment.MainHandWeapon == main
            && actor.Equipment.EquippedShield == shield && shield.CurrentHP == restored.CurrentHP && shield.WeaponAttachment.WeaponDef.BaseWeaponId == "shield-spikes");
        var wizardBuild = new FreeplayBuild { HeroId = "fenwick", Weapon = "dagger", OffHand = "shield" };
        var wizard = PresetCharacters.BuildFreeplay(wizardBuild, 1);
        Check("a caster can equip a basic shield with a free hand", wizard.Equipment.IsShieldInHand
            && FreeplayEquipmentChoices.For(FreeplayRoster.Find("fenwick"), FreeplayEquipmentSlot.OffHand, wizard, progress).Single(choice => choice.Id == "shield").CanEquip);
    }
}
