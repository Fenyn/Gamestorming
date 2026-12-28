using System.Collections.Generic;
using System.Linq;
using Ungilded.Rules;
using PF2e.Classes;
using PF2e.Equipment;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;

namespace Ungilded.Presets;

internal static partial class WayfarerClasses
{
    internal static AbilityScore Key(string name) => Initial(name).KeyAbility;
    internal static string Specialty(string name) => name switch
    {
        "Barbarian" => "Fury instinct", "Champion" => "Justice cause", "Witch" => "Grandmother Mulch",
        "Monk" => "Quiet Hand", "Ranger" => "Precision edge", "Druid" => "Leaf order",
        "Magus" => "Laughing Shadow", "Oracle" => "Battle mystery", "Thaumaturge" => "Chalice implement",
        "Bard" => "Maestro muse", "Psychic" => "Silent Whisper", "Swashbuckler" => "Braggart style",
        "Summoner" => "Stone eidolon", _ => name,
    };

    internal static ClassDefinition Build(string name, int level, SorcererChoice? sorcerer = null, System.Func<int, string?>? signature = null)
    {
        var c = Initial(name);
        var bloodline = name == "Sorcerer" ? (sorcerer ?? SorcererChoice.Default).CreateFeature() : null;
        c.SpellcastingSource = WayfarerCasting.Source(name, level, bloodline?.Tradition);
        c.ClassFeatures = new List<LeveledFeature>();
        // The bloodline grants the first Focus Point, so it resolves before the identity feature's fallback point.
        if (bloodline != null)
        {
            c.ClassFeatures.Add(new() { Level = 1, Feature = bloodline });
            c.ClassFeatures.Add(new() { Level = 1, Feature = new SorcerousPotencyFeature() });
            c.ClassFeatures.Add(new() { Level = 3, Feature = new SignatureSpellsFeature(WayfarerCasting.SignatureSelector(sorcerer?.Signature)) });
        }
        c.ClassFeatures.Add(new() { Level = 1, Feature = new WayfarerFeature(name, Specialty(name)) });
        if (name == "Psychic") c.ClassFeatures.Add(new() { Level = 1, Feature = new UnleashPsycheFeature() });
        if (name == "Barbarian")
        {
            c.ClassFeatures.Add(new() { Level = 1, Feature = new RageFeature() });
            c.ClassFeatures.Add(new() { Level = 1, Feature = new FuryInstinctFeature { FeatureId = "fury-instinct", DisplayName = "Fury instinct" } });
            c.ClassFeatures.Add(new() { Level = 1, Feature = new QuickTemperedFeature() });
            c.ClassFeatures.Add(new() { Level = 3, Feature = new FuriousFootfallsFeature { FeatureId = "furious-footfalls", DisplayName = "Furious Footfalls" } });
            c.ClassFeatures.Add(new() { Level = 5, Feature = new BrutalityFeature() });
            c.ClassFeatures.Add(new() { Level = 9, Feature = new RagingResistanceFeature() });
        }
        if (name is "Champion" or "Druid")
            c.ClassFeatures.Add(new() { Level = 1, Feature = new ShieldBlockFeature
                { FeatureId = "shield-block", DisplayName = "Shield Block", Category = FeatureCategory.ClassFeature } });
        if (name == "Champion")
        {
            c.ClassFeatures.Add(new() { Level = 1, Feature = new JusticeReaction() });
            c.ClassFeatures.Add(new() { Level = 9, Feature = Passive(JusticeReaction.Relentless, "Relentless Reaction", 9,
                "When your Retributive Strike hits, the foe takes persistent spirit damage equal to your Charisma modifier.") });
        }
        if (name == "Thaumaturge") c.ClassFeatures.Add(new() { Level = 9, Feature = new IntensifyVulnerability() });
        if (name == "Bard") c.ClassFeatures.Add(new() { Level = 1, Feature = new CounterPerformance() });
        if (name == "Psychic")
        {
            c.ClassFeatures.Add(new() { Level = 5, Feature = new ClarityOfFocus() });
            c.ClassFeatures.Add(new() { Level = 6, Feature = Passive(ShatterMind.Id, "Shatter Mind", 6,
                "A psi cantrip: mental damage to each foe in a 15-foot cone. Amped, the cone is 30 or 60 feet and the dice are d10s.") });
            c.ClassFeatures.Add(new() { Level = 10, Feature = ContagiousThought() });
        }
        if (name == "Monk")
        {
            c.ClassFeatures.Add(new() { Level = 3, Feature = Passive("incredible-movement", "Incredible Movement", 3,
                "+10 feet status to Speed while you wear no armor. The bonus rises by 5 feet every 4 levels.") });
            c.ClassFeatures.Add(new() { Level = 5, Feature = CriticalSpecialization("Expert Strikes",
                "A critical hit with a brawling unarmed attack adds its critical specialization effect.",
                (_, _, weapon) => weapon.WeaponDef.Group == WeaponGroup.Brawling && weapon.WeaponDef.Category == WeaponCategory.Unarmed) });
            c.ClassFeatures.Add(new() { Level = 9, Feature = new MetalStrikesFeature() });
        }
        if (name == "Ranger")
        {
            c.ClassFeatures.Add(new() { Level = 9, Feature = new RangersNaturesEdge() });
            c.ClassFeatures.Add(new() { Level = 5, Feature = CriticalSpecialization("Ranger Weapon Expertise",
                "A critical hit against your hunted prey adds the weapon's critical specialization effect.",
                (ranger, target, _) => WayfarerFeature.State(ranger).Prey == target) });
        }
        if (name == "Swashbuckler")
        {
            c.ClassFeatures.Add(new() { Level = 1, Feature = new BravadoFeature() });
            c.ClassFeatures.Add(new() { Level = 3, Feature = new OpportuneRiposte() });
            c.ClassFeatures.Add(new() { Level = 5, Feature = CriticalSpecialization("Weapon Expertise",
                "A critical hit adds the weapon's critical specialization effect.",
                (_, _, weapon) => weapon.WeaponDef.Category != WeaponCategory.Advanced) });
            c.ClassFeatures.Add(new() { Level = 9, Feature = Passive(SwashbucklerFeats.Exemplary, "Exemplary Finisher", 9,
                "A finisher that hits ends the foe's temporary immunity to your Demoralize.") });
        }
        if (name == "Witch") c.ClassFeatures.Add(new() { Level = 1, Feature = new PatronFamiliar() });
        if (name == "Druid") c.ClassFeatures.Add(new() { Level = 1, Feature = new LeshyFamiliar() });
        if (name == "Druid")
            c.ClassFeatures.Add(new() { Level = 1, Feature = new WildEmpathyFeature
                { FeatureId = "voice-of-nature", DisplayName = "Voice of Nature", Category = FeatureCategory.ClassFeature } });
        if (name == "Magus")
        {
            c.ClassFeatures.Add(new() { Level = 1, Feature = new ArcaneCascadeFeature() });
            c.ClassFeatures.Add(new() { Level = 7, Feature = Passive(StudiousSpells.Id, "Studious Spells", 7,
                "Your spellbook holds Gecko Grip and Blur. Right after you cast one of them, Arcane Cascade is a free action.") });
        }
        if (name is "Summoner" or "Bard" or "Oracle" or "Psychic")
            c.ClassFeatures.Add(new() { Level = 3, Feature = new SignatureSpellsFeature(WayfarerCasting.SignatureSelector(signature)) });
        if (name == "Summoner")
        {
            c.ClassFeatures.Add(new() { Level = 7, Feature = EidolonSymbiosis() });
        }
        if (SaveMastery(name) is { } mastery) c.ClassFeatures.Add(new() { Level = mastery.LevelRequirement, Feature = mastery });
        // Campaign level band: 1-10. Fresh and persistent characters query the same progression.
        void Bump(int at, ProficiencyLevel rank, params ProficiencyTarget[] targets)
        {
            foreach (var target in targets) c.ProficiencyProgressions.Add(new() { Level = at, Target = target, NewProficiency = rank });
        }
        var e = ProficiencyLevel.Expert;
        var m = ProficiencyLevel.Master;
        if (name is "Barbarian" or "Champion" or "Monk" or "Ranger" or "Magus" or "Thaumaturge" or "Swashbuckler")
            Bump(5, e, ProficiencyTarget.SimpleWeapon, ProficiencyTarget.UnarmedAttack,
                name == "Monk" ? ProficiencyTarget.SimpleWeapon : ProficiencyTarget.MartialWeapon);
        if (c.SpellProficiency != ProficiencyLevel.Untrained && name != "Champion")
            Bump(name is "Magus" or "Summoner" ? 9 : 7, e, ProficiencyTarget.SpellAttack);
        switch (name)
        {
            case "Barbarian": Bump(7,m,ProficiencyTarget.Fortitude); Bump(9,e,ProficiencyTarget.Reflex); break;
            case "Champion": Bump(7,e,ProficiencyTarget.Unarmored,ProficiencyTarget.LightArmor,ProficiencyTarget.MediumArmor,ProficiencyTarget.HeavyArmor); Bump(9,e,ProficiencyTarget.Reflex,ProficiencyTarget.ClassDC); Bump(9,m,ProficiencyTarget.Fortitude); break;
            case "Witch": case "Sorcerer": Bump(5,e,ProficiencyTarget.Fortitude); Bump(9,e,ProficiencyTarget.Reflex); break;
            case "Monk": Bump(5,e,ProficiencyTarget.Perception); Bump(7,m,ProficiencyTarget.Will); Bump(9,e,ProficiencyTarget.ClassDC); break;
            case "Ranger": Bump(3,e,ProficiencyTarget.Will); Bump(7,m,ProficiencyTarget.Reflex,ProficiencyTarget.Perception); Bump(9,e,ProficiencyTarget.ClassDC); break;
            case "Druid": Bump(3,e,ProficiencyTarget.Perception,ProficiencyTarget.Fortitude); Bump(5,e,ProficiencyTarget.Reflex); break;
            case "Magus": Bump(5,e,ProficiencyTarget.Reflex); Bump(9,e,ProficiencyTarget.Perception); Bump(9,m,ProficiencyTarget.Will); break;
            case "Oracle": Bump(7,m,ProficiencyTarget.Will); Bump(9,e,ProficiencyTarget.Fortitude); break;
            case "Thaumaturge": Bump(3,e,ProficiencyTarget.Reflex); Bump(7,m,ProficiencyTarget.Will); Bump(9,m,ProficiencyTarget.Perception); Bump(9,e,ProficiencyTarget.ClassDC); break;
            case "Bard": Bump(3,e,ProficiencyTarget.Reflex); Bump(9,e,ProficiencyTarget.Fortitude); Bump(9,m,ProficiencyTarget.Will); break;
            case "Psychic": Bump(5,e,ProficiencyTarget.Reflex); Bump(9,e,ProficiencyTarget.Fortitude); break;
            case "Summoner": Bump(3,e,ProficiencyTarget.Perception); Bump(9,e,ProficiencyTarget.Reflex); break;
            case "Swashbuckler": Bump(3,e,ProficiencyTarget.Fortitude); Bump(7,m,ProficiencyTarget.Reflex); Bump(9,e,ProficiencyTarget.ClassDC); break;
        }
        return c;
    }

    private static CharacterFeature Passive(string id, string name, int level, string description) => new()
        { FeatureId = id, DisplayName = name, Category = FeatureCategory.ClassFeature, LevelRequirement = level, Description = description };

    private static CharacterFeature CriticalSpecialization(string name, string description, System.Func<ICharacter, ICharacter, WeaponInstance, bool> qualifies)
        => new CriticalSpecializationFeature(qualifies)
            { FeatureId = "critical-specialization", DisplayName = name, Category = FeatureCategory.ClassFeature, LevelRequirement = 5, Description = description };

    /// <summary>The class feature that turns a success on one save into a critical success. The rank comes from the Bump table.</summary>
    private static SaveMasteryFeature? SaveMastery(string name) => name switch
    {
        "Barbarian" => new(SavingThrow.Fortitude, "juggernaut", "Juggernaut", 7),
        "Monk" => new(SavingThrow.Will, "path-to-perfection", "Path to Perfection", 7),
        "Oracle" => new(SavingThrow.Will, "mysterious-resolve", "Mysterious Resolve", 7),
        "Thaumaturge" => new(SavingThrow.Will, "disciplined-mind", "Disciplined Mind", 7),
        "Ranger" => new(SavingThrow.Reflex, "natural-reflexes", "Natural Reflexes", 7),
        "Swashbuckler" => new(SavingThrow.Reflex, "confident-evasion", "Confident Evasion", 7),
        "Bard" => new(SavingThrow.Will, "performers-heart", "Performer's Heart", 9),
        "Magus" => new(SavingThrow.Will, "will-mastery", "Will Mastery", 9),
        "Champion" => new(SavingThrow.Fortitude, "sacred-body", "Sacred Body", 9),
        _ => null,
    };

    private static CharacterFeature ContagiousThought()
    {
        var feature = Passive(ContagiousIdea.Id, "Contagious Idea", 10, "A psi cantrip: a pleasant or terrifying thought that spreads from one creature to the next.");
        feature.GrantedActions = [ClassActions.Create(ContagiousIdea.Id), ClassActions.Create(ContagiousIdea.Amped)];
        return feature;
    }

    private static CharacterFeature EidolonSymbiosis() => new()
    {
        FeatureId = "eidolon-symbiosis", DisplayName = "Eidolon Symbiosis", Category = FeatureCategory.ClassFeature, LevelRequirement = 7,
        Description = "Your eidolon gains Primal Roar and weapon specialization.",
        GrantedActions = [new ClassAction(ClassActions.All.Single(action => action.Id == "primal-roar"))],
    };

    internal static WeaponDefinition PowerfulFist() => new()
    {
        ItemName = "Powerful Fist", DamageDice = new DiceFormula(1,6,0), DamageType = DamageType.Bludgeoning,
        Category = WeaponCategory.Unarmed, Group = WeaponGroup.Brawling,
        Traits = new TraitCollection(new[] { new TraitDefinition { TraitId="agile",DisplayName="Agile" }, new TraitDefinition { TraitId="finesse",DisplayName="Finesse" }, new TraitDefinition { TraitId="unarmed",DisplayName="Unarmed" } }),
    };
}
