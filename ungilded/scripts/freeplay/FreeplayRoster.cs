using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Presets;
using PF2e.Data;

namespace Ungilded.Freeplay;

public sealed record FreeplayHero(string Id, string Name, string Class, bool Starter,
    int[] Abilities, string Weapon, string? Armor, string? Shield, Skill[] Skills);

public static class FreeplayRoster
{
    /// <summary>The Magus and the Summoner are not under the ORC licence, so their heroes wait for another class.</summary>
    private static readonly string[] HiddenClasses = ["Magus", "Summoner"];
    public static readonly IReadOnlyList<FreeplayHero> All = Create().Where(h => !HiddenClasses.Contains(h.Class)).ToList();
    public static FreeplayHero Find(string id) => All.First(h => h.Id == id);
    private static List<FreeplayHero> Create()
    {
        var heroes = new List<FreeplayHero>
        {
            new("player", "Aldric", "Fighter", true, [18,14,14,10,12,10], "longsword", "chain-mail", "steel-shield", [Skill.Athletics, Skill.Intimidation]),
            new("elara", "Elara", "Rogue", true, [12,18,12,12,14,12], "rapier", "leather-armor", null,
                [Skill.Thievery, Skill.Intimidation, Skill.Medicine, Skill.Deception, Skill.Acrobatics, Skill.Diplomacy, Skill.Society, Skill.Arcana]),
            new("fenwick", "Fenwick", "Wizard", true, [10,14,12,18,12,10], "staff", null, null, [Skill.Medicine]),
            new("tharr", "Tharr", "Cleric", true, [12,12,14,10,18,12], "scimitar", "breastplate", "steel-shield", [Skill.Diplomacy, Skill.Medicine]),
        };
        heroes.AddRange(BulwarkWayfarers.All.Select(h => new FreeplayHero(h.Id, h.Name,
            h.IntendedClass, h.Id is "arkus" or "flick", h.Abilities, h.Weapon, h.Armor, h.Shield, h.Skills)));
        // Ranger and Swashbuckler live in the original wayfarer catalog.
        heroes.Add(new("thistle", "Thistle", "Ranger", false, [12,18,14,10,14,10], "shortbow", "leather-armor", null, [Skill.Survival, Skill.Nature, Skill.Stealth]));
        heroes.Add(new("raven", "Raven", "Swashbuckler", false, [12,18,12,10,12,16], "rapier", "leather-armor", null, [Skill.Acrobatics, Skill.Intimidation]));
        return heroes.OrderByDescending(h => h.Starter).ToList();
    }
}

public sealed class FreeplayBuild
{
    public string HeroId { get; set; } = "";
    public string Weapon { get; set; } = "";
    public string? OffHand { get; set; }
    public string? Armor { get; set; }
    public string Racket { get; set; } = "thief";
    public string Doctrine { get; set; } = "warpriest";
    public string DoctrineDomain { get; set; } = "healing";
    public string Deity { get; set; } = "aveline";
    public DivineFontType Font { get; set; } = DivineFontType.Heal;
    public int? HealingFontSlots { get; set; }
    public SanctificationType? Sanctification { get; set; }
    public LegacyAlignment? Alignment { get; set; }
    public bool LegacyEvilAligned
    {
        get => Alignment is LegacyAlignment.LawfulEvil or LegacyAlignment.NeutralEvil or LegacyAlignment.ChaoticEvil;
        set
        {
            if (value && !LegacyEvilAligned) Alignment = LegacyAlignment.NeutralEvil;
            else if (!value && LegacyEvilAligned) Alignment = LegacyAlignment.Neutral;
        }
    }
    public string SyncreticDeity { get; set; } = "";
    public string SyncreticDomain { get; set; } = "";
    public List<string> SplinterDomains { get; set; } = new();
    public bool SplinterRetrained { get; set; }
    public string Emblazon { get; set; } = "";
    public string Instinct { get; set; } = "fury";
    public string InstinctChoice { get; set; } = "";
    public DamageType? ElementalEvolutionDamage { get; set; }
    public string Bloodline { get; set; } = SorcererChoice.DefaultBloodline;
    public string BloodlineChoice { get; set; } = SorcererChoice.DefaultChoice;
    public List<FreeplaySignature> Signatures { get; set; } = new();
    public Skill MastermindSkill { get; set; } = Skill.Arcana;
    public FreeplayMinorMagicChoice? MinorMagic { get; set; }
    public List<FreeplaySpellPick> Spells { get; set; } = new();
    public List<FreeplayPick> Picks { get; set; } = new();
    /// <summary>Wizard spellbook. Null uses the default book for the hero's level.</summary>
    public FreeplayWizardBook? WizardBook { get; set; }
    /// <summary>Wizard school and thesis. Null uses School of Battle Magic and Spell Blending.</summary>
    public FreeplayWizardChoice? Wizard { get; set; }
    public FreeplayBuild Copy() => new() { WizardBook = WizardBook?.Copy(), Wizard = Wizard?.Copy(), HeroId = HeroId, Weapon = Weapon, OffHand = OffHand, Armor = Armor, Racket = Racket, MastermindSkill = MastermindSkill,
        Doctrine = Doctrine, DoctrineDomain = DoctrineDomain, Emblazon = Emblazon, Instinct = Instinct, InstinctChoice = InstinctChoice,
        Deity = Deity, Font = Font, HealingFontSlots = HealingFontSlots, Sanctification = Sanctification, Alignment = Alignment,
        SyncreticDeity = SyncreticDeity, SyncreticDomain = SyncreticDomain, SplinterDomains = SplinterDomains.ToList(), SplinterRetrained = SplinterRetrained,
        ElementalEvolutionDamage = ElementalEvolutionDamage,
        Bloodline = Bloodline, BloodlineChoice = BloodlineChoice, Signatures = Signatures.Select(s => s with { }).ToList(),
        MinorMagic = MinorMagic?.Copy(), Spells = Spells.Select(p => p with { }).ToList(), Picks = Picks.Select(p => p with { }).ToList() };
}

public sealed record FreeplaySpellPick(int Rank, int Slot, string SpellId);

/// <summary>The signature spell a sorcerer chose for one spell rank.</summary>
public sealed record FreeplaySignature(int Rank, string SpellId);

public sealed record FreeplayPick(int Level, string Slot, string Option);
public sealed record FreeplaySlot(int Level, string Kind)
{
    public string Key => $"{Level}:{Kind}";
}
