using System.Collections.Generic;
using PF2e.Data;
using PF2e.Import;
using PF2e.Spellcasting;

namespace Ungilded.Data;

/// <summary>
/// Code-authored preset deities. Aveline is a faithful port of the Unity original's
/// ScriptableObject asset (Tactics/Assets/ScriptableObjects/Deities/Aveline.asset) — the engine's
/// DeityDefinition data type was already ported 1:1, so only the asset content lives here.
///
/// Consumed via CharacterBuildChoices.Deity: HealingFontFeature reads FontSpellIdentity to
/// configure the DivineFontPool, favored-weapon proficiency getters and WarpriestThirdDoctrine
/// read GetFavoredWeapon(), and RuntimeCharacterBuilder-style skill grants read DivineSkill.
///
/// GrantedSpells joins the Medic's preparable list via Spellcasting.GetAvailableSpellsForRank
/// (Remaster Cleric "Deity" class feature: granted spells are added to your spell list even
/// outside your tradition) — the grants reference the SAME canonical PresetSpells instances the
/// SpellDatabase registers, since prep validation compares by reference. Domain initial/advanced
/// focus spells are not authored (Domain Initiate is not part of the locked combos); the domains
/// carry ids/names only.
/// </summary>
public static partial class PresetDeities
{
    private static DeityDefinition? _aveline;

    /// <summary>
    /// Aveline, the Lady of Dawn — heal font, holy sanctification, favored weapon scimitar,
    /// divine skill Medicine, domains fire/healing/sun/truth. Requires GameDataLoader (the
    /// favored-weapon WeaponDefinition is resolved from the equipment packs); the instance is
    /// cached so every consumer shares the SAME WeaponDefinition reference — favored-weapon
    /// checks (WarpriestThirdDoctrine, WeaponAttackCalculator) compare by reference.
    /// </summary>
    public static DeityDefinition Aveline
    {
        get
        {
            _aveline ??= BuildAveline();
            return _aveline;
        }
    }

    private static DeityDefinition BuildAveline() => new()
    {
        DefinitionId = "aveline",
        DisplayName = "Aveline, the Lady of Dawn",

        DivineFontType = DivineFontType.Heal,
        AllowedFonts = [DivineFontType.Heal],
        // Same instance as the preset Heal spell's SpellDefinition.Identity (reference-compared).
        FontSpellIdentity = PresetSpells.HealIdentity,

        AllowedSanctification = SanctificationType.Holy,
        LegacyGoodAligned = true,
        AllowedFollowerAlignments = [LegacyAlignment.LawfulGood, LegacyAlignment.NeutralGood, LegacyAlignment.ChaoticGood],

        // Scimitar (martial sword) — resolved from the pack so the equipped weapon and the
        // favored weapon are the same definition instance (see BuildTharr).
        FavoredWeapon = GameDataLoader.FindEquipment("scimitar")?.ToWeaponDefinition(),

        DivineSkill = Skill.Medicine,
        KeyAttributes = new[] { AbilityScore.Constitution, AbilityScore.Wisdom },

        Domains = new List<DomainDefinition>
        {
            ClericDomainCatalog.Create("fire"),
            ClericDomainCatalog.Create("healing"),
            ClericDomainCatalog.Create("sun"),
            ClericDomainCatalog.Create("truth"),
        },

        AlternateDomains = new List<DomainDefinition> { ClericDomainCatalog.Create("repose") },

        GrantedSpells = new List<LeveledSpellGrant>
        {
            new() { SpellRank = 1, Spell = PresetSpells.Get(PresetSpells.BreatheFireId)! },
            new() { SpellRank = 3, Spell = PresetSpells.Get(PresetSpells.FireballId)! },
        },

        Description =
            "Goddess of the sun, healing, and mercy. Patron of healers and of soldiers who fight "
            + "without cruelty.",
        Edicts =
            "Destroy the undead, bring light to dark places, offer mercy to those who surrender",
        Anathema =
            "Create undead, abandon the wounded, extinguish a source of light in the darkness",
    };
}
