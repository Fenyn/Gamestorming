using System.Linq;
using PF2e.Data;
using PF2e.Import;
using PF2e.Spellcasting;

namespace Ungilded.Data;

public static partial class PresetDeities
{
    private static DeityDefinition? _nethys;
    public static DeityDefinition Nethys => _nethys ??= new()
    {
        DefinitionId = "nethys", DisplayName = "Nethys",
        DivineFontType = DivineFontType.Heal, FontSpellIdentity = DivineSpellCatalog.HealIdentity,
        AllowedFonts = [DivineFontType.Heal, DivineFontType.Harm],
        AllowedFollowerAlignments = [LegacyAlignment.NeutralGood, LegacyAlignment.LawfulNeutral, LegacyAlignment.Neutral,
            LegacyAlignment.ChaoticNeutral, LegacyAlignment.NeutralEvil],
        AllowedSanctification = SanctificationType.None,
        FavoredWeapon = GameDataLoader.FindEquipment("staff")!.ToWeaponDefinition(),
        DivineSkill = Skill.Arcana, KeyAttributes = [AbilityScore.Intelligence, AbilityScore.Wisdom],
        Domains = new[] { "destruction", "knowledge", "magic", "protection" }.Select(ClericDomainCatalog.Create).ToList(),
        GrantedSpells = [new() { SpellRank = 1, Spell = PresetSpells.Get("force-barrage")! },
            new() { SpellRank = 2, Spell = PresetSpells.Get("embed-message")! },
            new() { SpellRank = 3, Spell = PresetSpells.Get("levitate")! }],
        Edicts = "Seek out magical power and use it",
        Anathema = "Continually pursue mundane paths over magical ones",
    };
}
