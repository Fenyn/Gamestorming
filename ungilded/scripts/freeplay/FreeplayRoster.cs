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
    public static readonly IReadOnlyList<FreeplayHero> All = Create();

    /// <summary>The player's own hero as they are now. They are in no list, because only a homestead has one.</summary>
    private static FreeplayHero? _own;

    public static FreeplayHero Find(string id) => id == OwnHero.Id && _own != null ? _own : All.First(h => h.Id == id);
    public static bool Has(string id) => id == OwnHero.Id ? _own != null : All.Any(h => h.Id == id);
    public static FreeplayHero OfClass(string cls) => All.First(h => h.Class == cls);

    /// <summary>The roster hero whose class feats, spells and default path a hero uses: themselves, or for the player's own hero the one of
    /// their class.</summary>
    public static string ClassId(string id) => id == OwnHero.Id && _own != null ? OfClass(_own.Class).Id : id;

    /// <summary>Take the player's own hero from the save that is open. Null when it has none.</summary>
    public static void Seat(OwnHero? own)
    {
        _own = own == null ? null : OfClass(own.Class) with { Id = OwnHero.Id, Name = own.Name.Length > 0 ? own.Name : "New hero" };
        if (own != null) Data.OwnHeroArt.Wear(own.Look);
    }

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
    public List<string> SplinterDomains { get; set; } = new();
    public bool SplinterRetrained { get; set; }
    public string Emblazon { get; set; } = "";
    public string Instinct { get; set; } = "fury";
    public string InstinctChoice { get; set; } = "";
    public string Bloodline { get; set; } = SorcererChoice.DefaultBloodline;
    public string BloodlineChoice { get; set; } = SorcererChoice.DefaultChoice;
    public List<FreeplaySignature> Signatures { get; set; } = new();
    /// <summary>The familiar's daily abilities. A place with no pick has a default.</summary>
    public List<string> Familiar { get; set; } = new();
    public Skill MastermindSkill { get; set; } = Skill.Arcana;
    public List<FreeplaySpellPick> Spells { get; set; } = new();
    public List<FreeplayPick> Picks { get; set; } = new();
    /// <summary>Attribute boosts and skill increases the player chose. A level without one uses the engine's own choice.</summary>
    public List<FreeplayBoosts> Boosts { get; set; } = new();
    public List<FreeplaySkillIncrease> SkillIncreases { get; set; } = new();
    /// <summary>Wizard spellbook. Null uses the default book for the hero's level.</summary>
    public FreeplayWizardBook? WizardBook { get; set; }
    /// <summary>Wizard school and thesis. Null uses School of Battle Magic and Spell Blending.</summary>
    public FreeplayWizardChoice? Wizard { get; set; }
    /// <summary>The fighter feat Combat Flexibility gives today. Null uses a default one.</summary>
    public string? DailyFeat { get; set; }
    public FreeplayBuild Copy() => new() { DailyFeat = DailyFeat, WizardBook = WizardBook?.Copy(), Wizard = Wizard?.Copy(), Familiar = Familiar.ToList(), HeroId = HeroId, Weapon = Weapon, OffHand = OffHand, Armor = Armor, Racket = Racket, MastermindSkill = MastermindSkill,
        Doctrine = Doctrine, DoctrineDomain = DoctrineDomain, Emblazon = Emblazon, Instinct = Instinct, InstinctChoice = InstinctChoice,
        Deity = Deity, Font = Font, HealingFontSlots = HealingFontSlots, Sanctification = Sanctification,
        SplinterDomains = SplinterDomains.ToList(), SplinterRetrained = SplinterRetrained,
        Bloodline = Bloodline, BloodlineChoice = BloodlineChoice, Signatures = Signatures.Select(s => s with { }).ToList(),
        Spells = Spells.Select(p => p with { }).ToList(), Picks = Picks.Select(p => p with { }).ToList(),
        Boosts = Boosts.Select(b => b with { Abilities = b.Abilities.ToArray() }).ToList(), SkillIncreases = SkillIncreases.ToList() };
}

public sealed record FreeplaySpellPick(int Rank, int Slot, string SpellId);

/// <summary>The signature spell a sorcerer chose for one spell rank.</summary>
public sealed record FreeplaySignature(int Rank, string SpellId);

public sealed record FreeplayBoosts(int Level, AbilityScore[] Abilities);

public sealed record FreeplaySkillIncrease(int Level, Skill Skill);

public sealed record FreeplayPick(int Level, string Slot, string Option);
public sealed record FreeplaySlot(int Level, string Kind)
{
    public string Key => $"{Level}:{Kind}";
}
