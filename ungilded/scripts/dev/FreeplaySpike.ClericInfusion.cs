using System.Linq;
using System.Text.Json;
using PF2e.Actions;
using PF2e.RuleEvents.Features;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericInfusionAccess()
    {
        foreach (var (id, level) in new[] { ("divine-infusion", 4), ("selective-energy", 6), ("magic-hands", 6), ("raise-symbol", 4), ("channel-smite", 4),
            ("restorative-strike", 4), ("divine-weapon", 6) })
            Check($"{id} is unlockable at its native Cleric level", FreeplayOptions.Find(id).Level == level && !FreeplayOptions.StarterUnlocks.Contains(id));
        var build = new FreeplayBuild { HeroId = "tharr", Picks = [new(1, FreeplayOptions.Class, "healing-hands"),
            new(4, FreeplayOptions.Class, "divine-infusion"), new(6, FreeplayOptions.Class, "magic-hands")] };
        var saved = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(build.Copy()))!;
        var hero = PresetCharacters.BuildFreeplay(saved, 6);
        Check("Saved Cleric builds restore Infusion's native command and Magic Hands", hero.Features.GetAllGrantedActions().OfType<DivineInfusionAction>().Any()
            && hero.Features.ActiveFeatures.OfType<MagicHandsFeature>().Any());
        var martial = new FreeplayBuild { HeroId = "tharr", Picks = [new(2, FreeplayOptions.Class, "emblazon-armament"),
            new(4, FreeplayOptions.Class, "raise-symbol"), new(6, FreeplayOptions.Class, "channel-smite")], Emblazon = "shield" };
        var restored = PresetCharacters.BuildFreeplay(JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(martial))!, 6);
        Check("Saved Cleric builds restore both martial commands and their shield symbol", restored.Features.GetAllGrantedActions().OfType<RaiseSymbolAction>().Any()
            && restored.Features.GetAllGrantedActions().OfType<ChannelSmiteAction>().Any()
            && PF2e.Utilities.RaiseSymbolRules.IsSymbol(restored.Equipment.EquippedShield));
        var healingBuild = new FreeplayBuild { HeroId = "tharr", Picks = [new(4, FreeplayOptions.Class, "restorative-strike"), new(6, FreeplayOptions.Class, "divine-weapon")] };
        var healingHero = PresetCharacters.BuildFreeplay(JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(healingBuild))!, 6);
        Check("Saved Cleric builds restore Restorative Strike and the native Divine Weapon trigger", healingHero.Features.GetAllGrantedActions().OfType<RestorativeStrikeAction>().Any()
            && healingHero.Features.ActiveFeatures.OfType<DivineWeaponFeature>().Any());
        var noHands = new FreeplayBuild { HeroId = "tharr" }; var plain = PresetCharacters.BuildFreeplay(noHands, 6);
        Check("Magic Hands requires Healing Hands in build selection", FreeplayOptions.Eligible(noHands, new(6, FreeplayOptions.Class), plain)
            .All(option => option.Id != "magic-hands"));
        saved.Picks.RemoveAll(pick => pick.Level == 6); saved.Picks.Add(new(6, FreeplayOptions.Class, "selective-energy"));
        Check("Reconfiguration swaps in native Selective Energy", PresetCharacters.BuildFreeplay(saved, 6)
            .Features.ActiveFeatures.OfType<SelectiveEnergyFeature>().Any());
    }
}
