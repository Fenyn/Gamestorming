using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Import;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private void CheckCompletedFighterRange()
    {
        var source = FeatLookup.ClassFeats("fighter", 6).ToArray();
        Check("Fighter source audit includes every supported feat tier", new[] { 1, 2, 4, 6 }.All(level => source.Any(feat => feat.Level == level)));
        foreach (var feat in source)
        {
            var options = FreeplayOptions.All.Where(option => option.Heroes.Contains("player") && option.Level == feat.Level
                && (option.Id == feat.Slug || option.Id == feat.Slug + "-fighter" || feat.Slug == "advanced-weapon-training" && option.Id.StartsWith("advanced-weapon-training-"))).ToArray();
            Check($"{feat.Slug}: roster implementation at source level", options.Length > 0);
            foreach (var option in options)
            {
                var feature = option.Factory();
                Check($"{option.Id}: Core owns its granted actions", feature.GetType().Assembly == typeof(BaseAction).Assembly && feature.GrantedActions.All(action => action.GetType().Assembly == typeof(BaseAction).Assembly
                    && SkillActionCatalog.IdForGrantedAction(action) != null));
            }
        }
        foreach (string id in new[] { "lightning-swap", "barreling-charge", "haft-striker-stance" })
            Check($"{id}: requires an unlock", !FreeplayOptions.StarterUnlocks.Contains(id + "-fighter"));
        CheckWeaponInventoryPersistence();
    }
    private void CheckWeaponInventoryPersistence()
    {
        var build = new FreeplayBuild { HeroId = "player", Weapon = "longsword", OffHand = "shield-boss" };
        var actor = PresetCharacters.BuildFreeplay(build, 6);
        var original = actor.Equipment.MainHandWeapon;
        var axe = new WeaponInstance(GameDataLoader.FindEquipment("battle-axe").ToWeaponDefinition()) { PotencyBonus = 2, Striking = StrikingRuneLevel.Striking };
        actor.Equipment.CarryItem(axe);
        var choice = WeaponLoadout.GetChoices(actor).Single(loadout => loadout.MainHand == axe && loadout.OffHand == actor.Equipment.EquippedShield);
        Check("Lightning Swap has a carried axe and shield loadout", choice.Apply(actor));
        Check("the old weapon is retained in inventory", actor.Equipment.CarriedItems.Contains(original));
        var snapshot = FreeplayResources.Capture(actor);
        var restored = PresetCharacters.BuildFreeplay(build, 6); snapshot.Restore(restored);
        Check("held weapon and runes survive roster rebuilding", restored.Equipment.MainHandWeapon.ItemId == axe.ItemId
            && restored.Equipment.MainHandWeapon.PotencyBonus == 2 && restored.Equipment.MainHandWeapon.Striking == StrikingRuneLevel.Striking);
        Check("stowed weapon and shield attachment survive roster rebuilding", restored.Equipment.CarriedItems.OfType<WeaponInstance>().Any(weapon => weapon.ItemId == original.ItemId)
            && restored.Equipment.EquippedShield.WeaponAttachment?.WeaponDef.BaseWeaponId == "shield-boss" && restored.Equipment.IsShieldInHand);
        var json = System.Text.Json.JsonSerializer.Serialize(snapshot); var saved = System.Text.Json.JsonSerializer.Deserialize<FreeplayResources>(json)!;
        var loaded = PresetCharacters.BuildFreeplay(build, 6); saved.Restore(loaded);
        Check("saved inventory survives a JSON round trip", loaded.Equipment.MainHandWeapon.ItemId == axe.ItemId && loaded.Equipment.CarriedItems.Count == 1);
    }
}
