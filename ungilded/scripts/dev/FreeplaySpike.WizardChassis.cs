using System.Linq;
using System.Text.Json;
using PF2e.Classes;
using PF2e.Data;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckWizardChassis()
    {
        var plain = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "fenwick" }, 3);
        Check("Fenwick defaults to Battle Magic and Spell Blending", ArcaneSchoolFeature.Get(plain)?.Entry.Id == WizardSchoolCatalog.BattleMagic
            && plain.Spellcasting.HasSpellBlending && ArcaneBondFeature.Get(plain) != null);
        Check("Fenwick's light armor is untrained", plain.Stats.CharacterClass.LightArmorProficiency == ProficiencyLevel.Untrained);

        var progress = new FreeplayProgress { StartingLevel = 3, Party = ["fenwick", "player", "elara", "tharr"] };
        progress.Builds["fenwick"] = new() { HeroId = "fenwick", Wizard = new() { School = "rooted-wisdom", Branch = "uzunjati", Thesis = "spell-substitution" } };
        var json = JsonSerializer.Serialize(progress, SorcererJson);
        var build = JsonSerializer.Deserialize<FreeplayProgress>(json, SorcererJson)!.Builds["fenwick"];
        var rooted = PresetCharacters.BuildFreeplay(build, 3);
        Check("School, branch and thesis survive a save round trip", build.Wizard is { School: "rooted-wisdom", Branch: "uzunjati", Thesis: "spell-substitution" }
            && ArcaneSchoolFeature.Get(rooted)?.Branch?.Id == "uzunjati" && rooted.Spellcasting.HasSpellSubstitution);

        var unified = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "fenwick", Wizard = new() { School = WizardSchoolCatalog.UnifiedMagicalTheory } }, 3);
        var bonus = ArcaneSchoolFeature.Get(unified)?.BonusFeatFor(unified);
        Check("Unified magical theory has no school slot and drains once per rank", unified.Spellcasting.SchoolSlotSchool == null
            && ArcaneBondFeature.Get(unified)!.GrantedActions.Count == unified.Spellcasting.HighestSlotRank);
        Check("Unified magical theory's bonus feat is not drafted again", bonus == null
            || FreeplayOptions.Eligible(new FreeplayBuild { HeroId = "fenwick" }, new(2, FreeplayOptions.Class), unified).All(o => o.Factory().FeatureId != bonus.FeatureId));

        var familiar = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "fenwick", Wizard = new() { Thesis = "improved-familiar-attunement" } }, 3);
        Check("Improved Familiar Attunement grants a familiar and Drain Familiar", PF2e.Companions.FamiliarBond.For(familiar) != null
            && ArcaneBondFeature.Get(familiar)!.GrantedActions.Single() is DrainFamiliarAction);
        PF2e.Companions.FamiliarBond.Release(familiar);

        var nexus = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "fenwick", Wizard = new() { Thesis = "staff-nexus", StaffChargeRank = 2 } }, 3);
        var staff = StaffNexusFeature.Get(nexus)?.Staff(nexus);
        Check("Staff Nexus staff is held", staff != null && staff.IsHeld());
        Check($"Staff Nexus charges from an expended rank 2 spell (charges {staff?.ChargesAdded}, rank 2 prepared "
            + $"{nexus.Spellcasting.LeveledSpells.Count(s => s.Spell?.SpellLevel == 2)})", staff != null && staff.ChargesAdded == 2);
    }
}
