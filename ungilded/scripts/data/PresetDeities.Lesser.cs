using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Data;
using PF2e.Import;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;

namespace Ungilded.Data;

/// <summary>A god of the lesser seven: the words the player sees, and the choices a follower has.</summary>
public sealed record LesserGod(string Id, string Name, string StreetName, string StandsFor, string Symbol, string Weapon,
    DivineFontType[] Fonts, SanctificationType[] Sanctifications, Skill Skill, AbilityScore[] Attributes,
    string[] Domains, string[] AlternateDomains, (int Rank, string Spell)[] Spells, string Edicts = "")
{
    private DeityDefinition? _definition;

    /// <summary>One instance for each god, because favored weapons compare by reference.</summary>
    public DeityDefinition Definition => _definition ??= new()
    {
        DefinitionId = Id, DisplayName = Name,
        DivineFontType = Fonts[0],
        FontSpellIdentity = Fonts[0] == DivineFontType.Heal ? DivineSpellCatalog.HealIdentity : DivineSpellCatalog.HarmIdentity,
        AllowedFonts = [.. Fonts],
        AllowedSanctification = SanctificationType.None,
        FavoredWeapon = GameDataLoader.FindEquipment(Weapon)!.ToWeaponDefinition(),
        DivineSkill = Skill, KeyAttributes = Attributes,
        Domains = Domains.Select(ClericDomainCatalog.Create).ToList(),
        AlternateDomains = AlternateDomains.Select(ClericDomainCatalog.Create).ToList(),
        GrantedSpells = Spells.Select(grant => new LeveledSpellGrant { SpellRank = grant.Rank, Spell = PresetDeities.GrantedSpell(grant.Spell) }).ToList(),
        Edicts = Edicts,
    };
}

/// <summary>
/// The seven lesser gods. Domains and granted spells list only what the game has. Two main domains are missing, because their
/// first spells do nothing in a fight: cities (Castavel, Jorrimund) and fate (Emmerin). A god with no domain is not offered.
/// </summary>
public static partial class PresetDeities
{
    private const DivineFontType Heal = DivineFontType.Heal, Harm = DivineFontType.Harm;
    private const SanctificationType None = SanctificationType.None, Holy = SanctificationType.Holy, Unholy = SanctificationType.Unholy;

    private static readonly Dictionary<string, SpellCastAction> _granted = new();

    /// <summary>One instance for each spell a god grants. Most of them are on no hero's own list, so <see cref="PresetSpells"/> lacks them.</summary>
    internal static SpellCastAction GrantedSpell(string id)
    {
        if (PresetSpells.Get(id) is { } preset) return preset;
        if (!_granted.TryGetValue(id, out var spell)) _granted[id] = spell = SpellCatalog.Create(id);
        return spell;
    }

    /// <summary>The spell with this id if a lesser god grants it, or null.</summary>
    internal static SpellCastAction? FindGrantedSpell(string id)
        => Lesser.Any(god => god.Spells.Any(grant => grant.Spell == id)) ? GrantedSpell(id) : null;

    public static readonly IReadOnlyList<LesserGod> Lesser =
    [
        new("castavel", "Castavel", "The Fair Measure", "trade and law", "An empty pair of scales, sitting level.", "crossbow",
            [Heal, Harm], [None, Holy, Unholy], Skill.Society, [AbilityScore.Constitution, AbilityScore.Intelligence],
            ["earth", "travel", "wealth"], ["duty"], [(1, "illusory-object")],
            "Give full measure, earn what you have, keep to the written law"),
        new("jorrimund", "Jorrimund", "Jory", "drink and freedom", "A mug scratched into a wall.", "rapier",
            [Heal], [None, Holy], Skill.Athletics, [AbilityScore.Constitution, AbilityScore.Charisma],
            ["freedom", "indulgence", "might"], [], [(1, "fleet-step"), (2, "stupefy")]),
        new("ruvene", "Ruvene", "The Rain Wife", "weather and water", "A wet cloth on a line.", "trident",
            [Heal], [None], Skill.Survival, [AbilityScore.Constitution, AbilityScore.Wisdom],
            ["air", "nature", "travel", "water"], [], [(1, "gust-of-wind"), (3, "lightning-bolt")]),
        new("thessora", "Thessora", "The Blank Page", "magic", "A page, half of it blank and half inked black.", "staff",
            [Heal, Harm], [None, Holy, Unholy], Skill.Arcana, [AbilityScore.Intelligence, AbilityScore.Wisdom],
            ["destruction", "knowledge", "magic", "protection"], [], [(1, "force-barrage"), (2, "embed-message"), (3, "levitate")]),
        new("nevarine", "Nevarine", "Nobody", "crime and the underworld", "A gate pass with the name scratched out.", "shortsword",
            [Harm], [None, Unholy], Skill.Stealth, [AbilityScore.Dexterity, AbilityScore.Intelligence],
            ["trickery", "death", "secrecy", "wealth"], [], [(1, "illusory-disguise"), (2, "invisibility")]),
        new("emmerin", "Emmerin", "The Long Thread", "death and rebirth", "A knotted thread tied into a loop.", "dagger",
            [Heal], [None], Skill.Medicine, [AbilityScore.Constitution, AbilityScore.Wisdom],
            ["healing", "death", "knowledge"], [], [(1, "mindlink"), (3, "ghostly-weapon")]),
        new("haldrim", "Haldrim", "The Old Smith", "craft and home", "A bent nail.", "warhammer",
            [Heal], [None, Holy], Skill.Crafting, [AbilityScore.Constitution, AbilityScore.Wisdom],
            ["earth", "creation", "family", "protection"], ["duty"], [(1, "mindlink"), (3, "earthbind")],
            "Keep your word, do honest work, look after your tools and your street"),
    ];
}
