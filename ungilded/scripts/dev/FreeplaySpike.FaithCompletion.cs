using System.Linq;
using System.Text.Json;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckClericFaithCompletion()
    {
        Check("All three remaining Cleric feats have native and Freeplay entries", new[] { "false-faith", "splinter-faith", "syncretism" }
            .All(id => ClericFeatCatalog.Ids.Contains(id) && FreeplayOptions.Find(id).Factory().FeatureId == id));
        var syncretic = new FreeplayBuild { HeroId = "tharr", Deity = "aveline", Alignment = LegacyAlignment.NeutralGood,
            SyncreticDeity = "thessora", SyncreticDomain = "protection", Picks = [new(1, FreeplayOptions.Class, "syncretism")] };
        var priest = PresetCharacters.BuildFreeplay(syncretic, 6);
        Check("Warpriest Syncretism retains the primary faith and gains the second favored weapon", priest.BuildChoices.Deity.DefinitionId == "aveline"
            && FavoredWeaponRules.GetFavoredWeapons(priest).Count == 2
            && FavoredWeaponRules.IsFavored(priest, Ungilded.Data.PresetDeities.Aveline.FavoredWeapon)
            && FavoredWeaponRules.IsFavored(priest, FreeplayFaith.Deity("thessora").FavoredWeapon));
        var cloistered = syncretic.Copy(); cloistered.Doctrine = "cloistered-cleric";
        var scholar = PresetCharacters.BuildFreeplay(cloistered, 6);
        Check("Cloistered Syncretism grants the secondary domain's executable focus reaction", scholar.Spellcasting.LeveledSpells
            .Any(spell => spell.SpellId == "protectors-sacrifice") && scholar.Spellcasting.MaxFocusPoints == 2);
        Check("A Warpriest's second simple favored weapon receives the doctrine's free Deadly Simplicity",
            priest.Features.ActiveFeatures.OfType<DeadlySimplicityFeature>().Any());
        Check("Syncretism does not grant a second font or the second deity's ordinary spells", scholar.Spellcasting.DivineFont.FontMaxSlots == 5
            && !FreeplaySpellbook.Eligible(scholar, 1, 0).Any(spell => spell.SpellId == "force-barrage"));
        var invalid = syncretic.Copy(); invalid.Alignment = LegacyAlignment.ChaoticGood;
        Check("Incompatible follower alignments prevent Syncretism", !PresetCharacters.BuildFreeplay(invalid, 6).Features.ActiveFeatures.OfType<SyncretismFeature>().Any());
        var splinter = new FreeplayBuild { HeroId = "tharr", Doctrine = "cloistered-cleric", DoctrineDomain = "protection",
            SplinterDomains = ["protection", "healing", "fire", "repose"], Picks = [new(1, FreeplayOptions.Class, "splinter-faith")] };
        var sect = PresetCharacters.BuildFreeplay(splinter, 6);
        Check("Splinter Faith replaces the domain list without mutating the deity", DeityDomainRules.Primary(sect).Select(domain => domain.DefinitionId)
            .ToHashSet().SetEquals(splinter.SplinterDomains) && sect.BuildChoices.Deity.Domains.Any(domain => domain.DefinitionId == "sun"));
        Check("Cloistered doctrine can grant an outside Splinter domain", sect.Spellcasting.LeveledSpells.Any(spell => spell.SpellId == "protectors-sacrifice"));
        var json = JsonSerializer.Deserialize<FreeplayBuild>(JsonSerializer.Serialize(splinter.Copy()))!;
        Check("Splinter selections survive build copy and JSON", json.SplinterDomains.SequenceEqual(splinter.SplinterDomains)
            && PresetCharacters.BuildFreeplay(json, 6).Features.ActiveFeatures.OfType<SplinterFaithFeature>().Any());
        var twoOutside = splinter.Copy(); twoOutside.SplinterDomains = ["protection", "magic", "fire", "healing"];
        Check("Two outside domains fail native Splinter prerequisites", !PresetCharacters.BuildFreeplay(twoOutside, 6).Features.ActiveFeatures.OfType<SplinterFaithFeature>().Any());
        var later = splinter.Copy(); later.Picks = [new(2, FreeplayOptions.Class, "splinter-faith")];
        Check("A normal later-level pick cannot change faith", !PresetCharacters.BuildFreeplay(later, 6).Features.ActiveFeatures.OfType<SplinterFaithFeature>().Any());
        later.SplinterRetrained = true;
        Check("Retraining authorizes a later-level Splinter choice", PresetCharacters.BuildFreeplay(later, 6).Features.ActiveFeatures.OfType<SplinterFaithFeature>().Any());
        var droskar = new FreeplayBuild { HeroId = "tharr", Deity = "droskar", Weapon = "light-hammer",
            Picks = [new(1, FreeplayOptions.Class, "false-faith")] };
        var devotee = PresetCharacters.BuildFreeplay(droskar, 6);
        Check("Droskar's basic favored weapon is available without a blueprint", FreeplayEquipmentChoices.For(FreeplayRoster.Find("tharr"),
            FreeplayEquipmentSlot.Weapon, devotee, new()).Any(choice => choice.Id == "light-hammer" && choice.Starter && choice.CanEquip));
        var magicScholar = PresetCharacters.BuildFreeplay(new() { HeroId = "tharr", Deity = "thessora", Doctrine = "cloistered-cleric" }, 1);
        var weapons = FreeplayEquipmentChoices.For(FreeplayRoster.Find("tharr"), FreeplayEquipmentSlot.Weapon, magicScholar, new());
        Check("Changing faith grants its basic weapon while enforcing the previous weapon's proficiency", weapons.Any(choice => choice.Id == "staff" && choice.CanEquip)
            && weapons.Any(choice => choice.Id == "scimitar" && !choice.CanEquip));
        Check("Droskar exposes False Faith with its harmful font and unholy sanctification", devotee.Features.ActiveFeatures.OfType<FalseFaithFeature>().Any()
            && devotee.Spellcasting.DivineFont.HasFont(DivineSpellCatalog.HarmIdentity) && devotee.BuildChoices.Sanctification == SanctificationType.Unholy);
        Check("Every Droskar primary domain has an executable doctrine focus spell", FreeplayFaith.Domains(droskar).All(domain =>
        {
            var domainBuild = droskar.Copy(); domainBuild.Doctrine = "cloistered-cleric"; domainBuild.DoctrineDomain = domain;
            return PresetCharacters.BuildFreeplay(domainBuild, 6).Spellcasting.LeveledSpells.Any(spell => spell.SpellId == ClericDomainCatalog.Create(domain).InitialSpell.SpellId);
        }));
        using var session = new FreeplaySession(new() { Run = new() { Level = 2, Party = [later.Copy()],
            Current = new(1, FreeplayNodeKind.Retraining, 0, "forest", ""), CurrentResolved = true } }, Rules);
        Check("Retraining can reconfigure an existing Splinter feat", session.Retrain("tharr", "splinter-faith", null, null, later)
            && session.Heroes.Single().Features.ActiveFeatures.OfType<SplinterFaithFeature>().Any());
        session.Run.Drafts.Add(new() { HeroId = "tharr", Level = 4, Slot = FreeplayOptions.Class });
        Check("Saved retraining permission does not offer Splinter in ordinary later drafts", session.PrepareDraft()?.Options.Contains("splinter-faith") != true);
        var originalFaith = new FreeplayBuild { HeroId = "tharr", Deity = "thessora", Alignment = LegacyAlignment.NeutralEvil };
        using var draftSession = new FreeplaySession(new() { Run = new() { Level = 2, Party = [originalFaith],
            Drafts = [new() { HeroId = "tharr", Level = 2, Slot = FreeplayOptions.Class, Options = ["syncretism"] }] } }, Rules);
        var changedAlignment = originalFaith.Copy(); changedAlignment.Alignment = LegacyAlignment.NeutralGood; changedAlignment.SyncreticDeity = "aveline";
        Check("A Syncretism level-up choice cannot change the existing alignment", !draftSession.Choose("syncretism", null, null, changedAlignment)
            && draftSession.Run.Drafts.Count == 1 && originalFaith.Alignment == LegacyAlignment.NeutralEvil);
        var compatible = originalFaith.Copy(); compatible.SyncreticDeity = "droskar";
        Check("A locked Syncretism draft can select a compatible secondary faith without changing the primary",
            draftSession.Choose("syncretism", null, null, compatible) && draftSession.Heroes.Single().Features.ActiveFeatures.OfType<SyncretismFeature>().Any()
            && draftSession.Heroes.Single().BuildChoices.Deity.DefinitionId == "thessora");
    }
}
