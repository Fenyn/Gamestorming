using System.Linq;
using PF2e.Data;
using PF2e.Import;
using PF2e.Spellcasting;

namespace Ungilded.Data;

public static partial class PresetDeities
{
    private static DeityDefinition? _droskar;
    public static DeityDefinition Droskar => _droskar ??= new()
    {
        DefinitionId = "droskar", DisplayName = "Droskar",
        DivineFontType = DivineFontType.Harm, FontSpellIdentity = DivineSpellCatalog.HarmIdentity,
        AllowedFonts = [DivineFontType.Harm],
        AllowedFollowerAlignments = [LegacyAlignment.LawfulEvil, LegacyAlignment.NeutralEvil, LegacyAlignment.ChaoticEvil],
        AllowedSanctification = SanctificationType.Unholy,
        FavoredWeapon = GameDataLoader.FindEquipment("light-hammer")!.ToWeaponDefinition(),
        DivineSkill = Skill.Crafting, KeyAttributes = [AbilityScore.Constitution, AbilityScore.Intelligence],
        Domains = new[] { "duty", "earth", "trickery", "tyranny" }.Select(ClericDomainCatalog.Create).ToList(),
        AlternateDomains = [ClericDomainCatalog.Create("fire")],
        GrantedSpells = [new() { SpellRank = 1, Spell = PresetSpells.Get("ant-haul")! },
            new() { SpellRank = 3, Spell = PresetSpells.Get("haste")! }],
        Edicts = "Achieve goals at any cost, continually improve your abilities, establish dominance, work ceaselessly",
        Anathema = "Fail to work toward goals or grow in skill, relax excessively or give in to sloth",
    };
}
