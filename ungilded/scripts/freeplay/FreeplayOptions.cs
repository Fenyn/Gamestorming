using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Data;
using Ungilded.Presets;
using Ungilded.Rules;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;

namespace Ungilded.Freeplay;

public sealed record FreeplayOption(string Id, string Slot, string[] Heroes, int Level,
    Func<CharacterFeature> Factory, string? Requires = null, string? Boss = null)
{
    public string Name => Factory().DisplayName;
    public string Description => Factory().Description;
}

/// <summary>Only executable features enter a draft. Unlock state never filters run offers.</summary>
public static partial class FreeplayOptions
{
    public const string Class = "Class feat", Archetype = "Free archetype", General = "General feat", Skill = "Skill feat";
    public const string Fury = "Fury feat";
    public static readonly IReadOnlyList<FreeplayOption> All = Create().ToList();
    public static readonly IReadOnlySet<string> StarterUnlocks = new HashSet<string>
    {
        "sudden-charge", "nimble-dodge", "reactive-shield-fighter", "raging-intimidation", "tumble-behind-swashbuckler",
        "cantrip-expansion", "reach-spell", "healing-hands", "shake-it-off", "wounded-rage", "reactive-strike-barbarian",
    }.Concat(ClassChoices.FeatureIds).Concat(ClassChoices.Lessons).ToHashSet();
    public static FreeplayOption Find(string id) => All.First(f => f.Id == id);

    private static List<FreeplayOption> Create()
    {
        var result = new List<FreeplayOption>();
        var tracked = RosterFeats.Tracks.SelectMany(t => t.Value.Select(p => (Hero: t.Key, Id: p.Id)))
            .Concat(new (string Hero, string Id)[] { ("elara", "tumble-behind-swashbuckler") });
        foreach (var group in tracked.GroupBy(p => p.Id))
        {
            string id = group.Key;
            int level = id == "tumble-behind-swashbuckler" ? 1 : FeatLookup.Find(id)?.Level ?? RosterFeats.MinimumLevel(id);
            result.Add(new(id, Class, group.Select(p => p.Hero).Distinct().ToArray(), level,
                () => RosterFeats.Build(id), Boss: id is "quick-shield-block" or "opportune-backstab" ? "iron" : null));
        }
        void Add(string id, int level, string[] heroes, Func<CharacterFeature> factory) =>
            result.Add(new(id, Class, heroes, level, factory));
        Add("reactive-shield-fighter", 1, ["player"], () => Mark(new ReactiveShieldFeature(), "reactive-shield-fighter", "Reactive Shield",
            "Raise your shield as a reaction when a melee Strike would hit you.", 1));
        Add("raging-intimidation", 1, ["arkus"], () => BarbarianFeatCatalog.Create("raging-intimidation"));
        Add("youre-next", 1, ["elara"], () => RosterFeats.Build("youre-next"));
        Add("distracting-feint", 2, ["elara"], () => Mark(new DistractingFeintFeature(), "distracting_feint",
            "Distracting Feint", "A successful Feint also penalizes the target's Perception and Reflex saves.", 2));
        Add("double-slice-fighter", 1, ["player"], () => Spellshape("double-slice-fighter", "Double Slice",
            "Strike with two melee weapons against one target.", new PF2e.Actions.DoubleSliceAction(), 1));
        Add("combat-assessment-fighter", 1, ["player"], () => Mark(new CombatAssessmentFeature(), "combat-assessment-fighter", "Combat Assessment",
            "Make a melee Strike. On a hit, optionally Recall Knowledge at no extra action cost; a critical hit grants +2 circumstance to the check. The target becomes immune to Combat Assessment for 1 day.", 1));
        Add("exacting-strike-fighter", 1, ["player"], () => Mark(new ExactingStrikeFeature(), "exacting-strike-fighter", "Exacting Strike",
            "A failed Strike does not increase your multiple attack penalty.", 1));
        Add("snagging-strike-fighter", 1, ["player"], () => Mark(new SnaggingStrikeFeature(), "snagging-strike-fighter", "Snagging Strike",
            "On a hit with one hand free, the target is off-guard until your next turn or until it leaves your reach.", 1));
        Add("point-blank-stance-fighter", 1, ["player"], () => Mark(new PointBlankStanceFeature(), "point-blank-stance-fighter",
            "Point-Blank Stance", "Ignore Volley penalties and deal +2 damage within the first range increment.", 1));
        Add("vicious-swing-fighter", 1, ["player"], () => Mark(new ViciousSwingFeature(), "vicious-swing-fighter", "Vicious Swing",
            "A melee Strike deals extra weapon damage dice on a hit.", 1));
        Add("furious-focus-fighter", 6, ["player"], () => Mark(new FuriousFocusFeature(), "furious-focus-fighter",
            "Furious Focus", "With a melee weapon wielded in two hands, Vicious Swing counts as one attack toward your multiple attack penalty.", 6));
        Add("assisting-shot-fighter", 2, ["player"], () => Mark(new AssistingShotFeature(), "assisting-shot-fighter", "Assisting Shot",
            "On a hit, the next creature other than you to attack the target before your next turn gains +1, or +2 on a critical hit.", 2));
        Add("blade-brake-fighter", 2, ["player"], () => Mark(new BladeBrakeFeature(), "blade-brake-fighter", "Blade Brake",
            "When forced movement would move you beside a hard surface, spend your reaction to reduce movement of 20 feet or more to 5 feet. Shorter movement stops.", 2));
        Add("brutish-shove-fighter", 2, ["player"], () => Mark(new BrutishShoveFeature(), "brutish-shove-fighter", "Brutish Shove",
            "Strike with a two-handed melee weapon, then attempt a free Shove.", 2));
        Add("combat-grab-fighter", 2, ["player"], () => Mark(new CombatGrabFeature(), "combat-grab-fighter", "Combat Grab",
            "Make a melee Strike with one hand free. On a hit, grab the target.", 2));
        Add("dueling-parry-fighter", 2, ["player"], () => Mark(new DuelingParryFeature(), "dueling-parry-fighter", "Dueling Parry",
            "Gain a +2 circumstance bonus to AC until your next turn while wielding one one-handed melee weapon.", 2));
        Add("twin-parry-fighter", 4, ["player"], () => Mark(new TwinParryFeature(new PF2e.Equipment.TwinParryEffect()), "twin-parry-fighter", "Twin Parry",
            "While wielding two melee weapons, gain +1 circumstance AC until your next turn, or +2 if either has Parry. Losing either weapon ends the bonus.", 4));
        Add("swipe-fighter", 4, ["player"], () => Mark(new SwipeFeature(), "swipe-fighter", "Swipe",
            "Make one melee Strike against up to two adjacent enemies within reach. Share the attack and damage rolls; Sweep applies to both. Counts as two attacks for multiple attack penalty.", 4));
        Add("slam-down-fighter", 4, ["player"], () => Mark(new SlamDownFeature(), "slam-down-fighter", "Slam Down",
            "Make a melee Strike, then optionally Trip if it hits and deals damage. MAP does not increase between attacks; a two-handed melee weapon waives Trip's free-hand requirement.", 4));
        Add("double-shot-fighter", 4, ["player"], () => Mark(new DoubleShotFeature(), "double-shot-fighter", "Double Shot",
            "Make two ranged Strikes against separate targets at -2. MAP does not increase between shots. Requires reload 0.", 4));
        Add("triple-shot-fighter", 6, ["player"], () => Mark(new TripleShotFeature(), "triple-shot-fighter", "Triple Shot",
            "Double Shot can repeat targets. You can spend three actions to make three shots at -4 with MAP held constant.", 6));
        Add("dual-handed-assault-fighter", 4, ["player"], () => Mark(new DualHandedAssaultFeature(), "dual-handed-assault-fighter", "Dual-Handed Assault",
            "Strike with a one-handed melee weapon using a temporary two-hand grip. Gain its Two-Hand die and circumstance damage equal to weapon dice, or a one-step die increase if it lacks Two-Hand. Keep one-hand feat effects.", 4));
        Add("advantageous-assault-fighter", 6, ["player"], () => Mark(new AdvantageousAssaultFeature(), "advantageous-assault-fighter", "Advantageous Assault",
            "Press. Strike a grabbed, prone, or restrained target. Circumstance damage equals your weapon dice, plus 2 in two hands. An ordinary failure deals that much weapon-type damage.", 6));
        Add("quick-reversal-fighter", 4, ["player"], () => Mark(new QuickReversalFeature(), "quick-reversal-fighter", "Quick Reversal",
            "Press and Flourish. Strike two enemies flanking you with the same melee weapon and MAP. Only the first increases MAP.", 4));
        Add("parting-shot-fighter", 4, ["player"], () => Mark(new PartingShotFeature(), "parting-shot-fighter", "Parting Shot",
            "Step, then make a ranged Strike. Your target is off-guard against that attack. Requires a loaded ranged weapon or reload 0.", 4));
        Add("powerful-shove-fighter", 4, ["player"], () => Mark(new PowerfulShoveFeature(), "powerful-shove-fighter", "Powerful Shove",
            "Aggressive Block and Brutish Shove affect foes up to two sizes larger. A Shove or shield, club, or polearm critical knockback into a solid object deals your Strength modifier in damage, minimum 1.", 4));
        Add("revealing-stab-fighter", 6, ["player"], () => Mark(new RevealingStabFeature(), "revealing-stab-fighter", "Revealing Stab",
            "Make a piercing melee Strike with reduced concealed and hidden targeting checks. On a damaging hit, you can release and lodge the weapon in a corporeal target to reveal its location until removed with two Interact actions.", 6));
        Add("ricochet-stance-fighter", 6, ["player"], () => Mark(new RicochetStanceFeature(), "ricochet-stance-fighter", "Ricochet Stance",
            "Thrown bludgeoning and slashing weapons return within their first range increment if you have a free hand. Beyond it, the weapon returns one increment toward you and falls to the ground.", 6));
        foreach (var group in Enum.GetValues<WeaponGroup>())
        {
            string trainingId = $"advanced-weapon-training-{group.ToString().ToLowerInvariant()}-fighter";
            Add(trainingId, 6, ["player"], () => Mark(new AdvancedWeaponTrainingFeature(group), trainingId, $"Advanced Weapon Training ({group})",
                $"Advanced weapons in the {group} group use your martial proficiency for that group.", 6));
        }
        Add("aggressive-block-fighter", 2, ["player"], () => Mark(new AggressiveBlockFeature(), "aggressive-block-fighter", "Aggressive Block",
            "After Shield Block against an adjacent opponent your size or smaller, it chooses to move 5 feet or become off-guard until your next turn. You choose the direction; an obstructed move makes it off-guard.", 2));
        Add("disarming-stance-fighter", 6, ["player"], () => Mark(new DisarmingStanceFeature(), "disarming-stance-fighter", "Disarming Stance",
            "With one one-handed melee weapon and nothing else held, gain +1 circumstance to Disarm checks and +2 circumstance Reflex DC against Disarm. Disarm creatures up to two sizes larger.", 6));
        Add("guardians-deflection-fighter", 6, ["player"], () => Mark(new GuardiansDeflectionFeature(), "guardians-deflection-fighter", "Guardian's Deflection",
            "React to an attack against an ally within melee reach. With one one-handed melee weapon and nothing else held, grant +2 circumstance AC if it changes the hit or critical hit. You must see the attacker.", 6));
        Add("dazing-blow-fighter", 6, ["player"], () => Mark(new DazingBlowFeature(), "dazing-blow-fighter", "Dazing Blow",
            "Press. Make a bludgeoning melee Strike against a creature you have grabbed. On a hit, it saves against your class DC or becomes stunned; incapacitation applies.", 6));
        Add("shatter-defenses-fighter", 6, ["player"], () => Mark(new ShatterDefensesFeature(), "shatter-defenses-fighter", "Shatter Defenses",
            "Press. A damaging melee hit makes a frightened target off-guard until its fear ends. If already off-guard to you, its frightened value cannot fall below 1 until your next turn.", 6));
        Add("rebounding-toss-fighter", 2, ["player"], () => Mark(new ReboundingTossFeature(), "rebounding-toss-fighter", "Rebounding Toss",
            "On a hit with a thrown weapon, make another Strike against a different foe within 10 feet of the first.", 2));
        Add("sleek-reposition-fighter", 2, ["player"], () => Mark(new SleekRepositionFeature(), "sleek-reposition-fighter", "Sleek Reposition",
            "Strike with a finesse weapon or polearm. On a hit, reposition the target.", 2));
        Add("second-wind-barbarian", 2, ["arkus"], () => new SecondWindFeature());
        Add("quick-tempered-barbarian", 1, ["arkus"], () => new QuickTemperedFeature());
        Add("furious-footfalls-barbarian", 4, ["arkus"], () => new FuriousFootfallsFeature
            { FeatureId = "furious-footfalls", DisplayName = "Furious Footfalls", Category = FeatureCategory.ClassFeature, LevelRequirement = 3,
                Description = "Gain 5 feet of Speed, or 10 feet while raging." });
        Add("reactive-strike-barbarian", 6, ["arkus"], () => Mark(new ReactiveStrikeFeature(), "reactive-strike-barbarian",
            "Reactive Strike", "Strike a foe that leaves your reach or uses a triggering action.", 6));
        Add("shield-warden-fighter", 6, ["player"], () => Mark(new ShieldWardenFeature(), "shield-warden-fighter",
            "Shield Warden", "Use Shield Block to reduce damage to an adjacent ally while your shield is raised.", 6));
        Add("quickened-casting-fenwick", 10, ["fenwick"], () => Spellshape("quickened-casting-fenwick", "Quickened Casting",
            "Once per day, reduce the actions needed for your next eligible spell by 1.",
            new PF2e.Actions.QuickenedCastingAction { ActionId = "quickened-casting", ActionName = "Quickened Casting", ActionCostCount = 0, IsFreeAction = true }, 10));
        Add("communal-healing", 4, ["tharr"], () => Mark(new CommunalHealingFeature(), "communal-healing",
            "Communal Healing", "When your Heal spell restores an ally's Hit Points, you regain Hit Points equal to its rank.", 4));
        Add("steady-spellcasting-tharr", 6, ["tharr"], () => Mark(new SteadySpellcastingFeature(), "steady-spellcasting-tharr",
            "Steady Spellcasting", "A DC 15 flat check can prevent a reaction from disrupting your spell.", 6));
        Add("divine-weapon", 6, ["tharr"], () => Mark(new DivineWeaponFeature(), "divine-weapon",
            "Divine Weapon", "After casting Heal or Harm with a divine font slot, your weapon deals extra spirit damage this turn.", 6));
        Add("turn-undead", 10, ["tharr"], () => Mark(new TurnUndeadFeature(), "turn-undead",
            "Turn Undead", "Channel effects can make undead flee on a critical failure.", 10));
        result.Add(new("archer-dedication", Archetype, [], 2, () => new ArcherDedicationFeature
        {
            FeatureId = "archer-dedication", DisplayName = "Archer Dedication",
            Description = "Treat martial bows as simple weapons and advanced bows as martial weapons.",
            Category = FeatureCategory.DedicationFeat, LevelRequirement = 2,
        }));
        result.Add(new("bastion-dedication", Archetype, [], 2, PresetClasses.BuildBastionDedication));
        result.Add(new("disarming-block", Archetype, [], 4, PresetClasses.BuildDisarmingBlock, "bastion-dedication"));
        result.Add(new("dual-weapon-warrior-dedication", Archetype, [], 2, PresetClasses.BuildDualWeaponWarriorDedication));
        result.Add(new("dual-thrower", Archetype, [], 4, PresetClasses.BuildDualThrower, "dual-weapon-warrior-dedication"));
        result.Add(new("marshal-dedication", Archetype, [], 2, PresetClasses.BuildMarshalDedication));
        result.Add(new("inspiring-marshal-stance", Archetype, [], 4, PresetClasses.BuildInspiringMarshalStance, "marshal-dedication", "wild"));
        result.Add(new("medic-dedication", Archetype, [], 2, PresetClasses.BuildMedicDedication, "battle-medicine"));
        result.Add(new("treat-condition", Archetype, [], 4, PresetClasses.BuildTreatCondition, "medic-dedication"));
        result.Add(new("battle-medicine", Skill, [], 1, PresetClasses.BuildBattleMedicine));
        result.Add(new("cat-fall", Skill, [], 1, () => MarkSkill(new CatFallFeature(), "cat-fall", "Cat Fall",
            "Treat falls as 10 feet shorter, or 25 feet with expert Acrobatics and 50 feet with master Acrobatics. Legendary Acrobatics prevents fall damage.")));
        result.Add(new("powerful-leap", Skill, [], 2, () =>
        {
            var feat = MarkSkill(new PowerfulLeapFeature(), "powerful-leap", "Powerful Leap",
                "Leap 5 feet farther, and jump 5 feet up with a vertical Leap.");
            feat.LevelRequirement = 2; return feat;
        }));
        result.Add(new("intimidating-glare", Skill, [], 1, Ungilded.Content.PrologueOrigins.IntimidatingGlare));
        result.Add(new("intimidating-prowess", Skill, [], 2, Ungilded.Content.PrologueOrigins.IntimidatingProwess));
        result.Add(new("toughness", General, [], 1, () => Named(new ToughnessFeature(), "toughness", "Toughness", "Maximum HP increases by your level. Recovery checks have a DC 1 lower.")));
        result.Add(new("fleet", General, [], 1, () => Named(new FleetFeature(), "fleet", "Fleet", "Speed increases by 5 feet.")));
        result.Add(new("incredible-initiative", General, [], 1, () => Named(new IncredibleInitiativeFeature(), "incredible-initiative", "Incredible Initiative", "+2 circumstance bonus to initiative.")));
        result.Add(new("diehard", General, [], 1, () => Named(new DiehardFeature(), "diehard", "Diehard", "Death occurs at dying 5 instead of dying 4.")));
        result.Add(new("ride", General, [], 1, () => Named(new RideFeature(), "ride", "Ride", "Your command to a mount to move always works. One command gives the mount two actions, once a turn.")));
        AddRemainingFighterOptions(result);
        AddRogueOptions(result);
        AddBarbarianOptions(result);
        AddClericOptions(result);
        AddSorcererOptions(result);
        AddWizardOptions(result);
        AddClassFeatureOptions(result);
        AddLowLevelFeats(result);
        return result;
    }

    private static CharacterFeature Spellshape(string id, string name, string description, PF2e.Actions.BaseAction action, int level)
    {
        var feature = new CharacterFeature { FeatureId = id, DisplayName = name, Description = description,
            Category = FeatureCategory.ClassFeat, LevelRequirement = level };
        feature.GrantedActions.Add(action); return feature;
    }
    private static CharacterFeature Mark(CharacterFeature feature, string id, string name, string description, int level)
    {
        feature.FeatureId = id; feature.DisplayName = name; feature.Description = description;
        feature.Category = FeatureCategory.ClassFeat; feature.LevelRequirement = level; return feature;
    }

    private static CharacterFeature Named(CharacterFeature feature, string id, string name, string description)
    {
        feature.FeatureId = id; feature.DisplayName = name; feature.Description = description;
        feature.Category = FeatureCategory.GeneralFeat; feature.LevelRequirement = 1;
        return feature;
    }

    private static CharacterFeature MarkSkill(CharacterFeature feature, string id, string name, string description)
    {
        feature.FeatureId = id; feature.DisplayName = name; feature.Description = description;
        feature.Category = FeatureCategory.SkillFeat; feature.LevelRequirement = 1;
        return feature;
    }

    /// <summary>Classes whose pack classFeatLevels (classes/&lt;class&gt;.json) include level 1. Every class has one at each even level.</summary>
    public static readonly IReadOnlySet<string> LevelOneClassFeat = new HashSet<string>
        { "Barbarian", "Champion", "Fighter", "Monk", "Ranger", "Rogue", "Swashbuckler", "Thaumaturge" };

    public static IEnumerable<FreeplaySlot> Slots(string heroId, int level, string instinct = "fury")
    {
        string cls = FreeplayRoster.Find(heroId).Class;
        if (LevelOneClassFeat.Contains(cls)) yield return new(1, Class);
        if (HasFeatureChoice(cls, 1)) yield return new(1, Feature);
        if (cls == "Rogue") yield return new(1, Skill);
        if (cls == "Barbarian" && instinct == "fury") yield return new(1, Fury);
        for (int n = 2; n <= level; n++)
        {
            if (HasFeatureChoice(cls, n)) yield return new(n, Feature);
            if (n % 2 == 0) yield return new(n, Class);
            // Before the archetype: Medic Dedication needs Battle Medicine.
            if (n % 2 == 0 || cls == "Rogue") yield return new(n, Skill);
            if (n % 2 == 0) yield return new(n, Archetype);
            if (n % 4 == 3) yield return new(n, General);
        }
    }

    public static List<FreeplayOption> Eligible(FreeplayBuild build, FreeplaySlot slot, PF2eCharacter hero,
        IReadOnlySet<string>? unlocked = null)
    {
        hero = FreeplayFlexibility.Permanent(build, hero);
        if (slot.Kind == Fury && !hero.Features.ActiveFeatures.OfType<FuryInstinctFeature>().Any()) return [];
        var chosen = build.Picks.Where(p => p.Level <= slot.Level).Select(p => p.Option).ToHashSet();
        return Candidates(build, slot, unlocked, chosen).Where(o => !FreeplayDoctrines.Granted(hero, o) && !FreeplayWizardChassis.Granted(hero, o)
            && Prerequisites(o, hero, chosen)).ToList();
    }

    // An empty catalog result needs no character. Runtime grants and prerequisites still use Eligible.
    internal static bool HasCandidates(FreeplayBuild build, FreeplaySlot slot, IReadOnlySet<string>? unlocked = null)
        => Candidates(build, slot, unlocked,
            build.Picks.Where(p => p.Level <= slot.Level).Select(p => p.Option).ToHashSet()).Any();

    private static IEnumerable<FreeplayOption> Candidates(FreeplayBuild build, FreeplaySlot slot,
        IReadOnlySet<string>? unlocked, HashSet<string> chosen)
        => All.Where(option => MatchesSlot(option, slot)
            && (option.Heroes.Length == 0 || option.Heroes.Contains(FreeplayRoster.ClassId(build.HeroId)))
            && (slot.Kind != Class || ReachesLevel(option, FreeplayRoster.ClassId(build.HeroId), slot.Level))
            && (unlocked == null || unlocked.Contains(option.Id))
            && !chosen.Contains(option.Id)
            && !(ClassChoices.Lessons.Contains(option.Id) && chosen.Overlaps(ClassChoices.Lessons))
            && IsChoice(option));

    /// <summary>A class feature is a choice only in its own kind of slot; elsewhere the class grants it.</summary>
    private static bool IsChoice(FreeplayOption option) => option.Slot == Feature || option.Factory().Category != FeatureCategory.ClassFeature;

    public static IEnumerable<FreeplayOption> ForSlot(FreeplaySlot slot) => All.Where(option =>
        MatchesSlot(option, slot) && IsChoice(option));

    private static bool MatchesSlot(FreeplayOption option, FreeplaySlot slot)
        => option.Slot == (slot.Kind == Fury ? Class : slot.Kind)
            && (slot.Kind == Feature ? option.Level == slot.Level : option.Level <= (slot.Kind == Fury ? 1 : slot.Level));

    private static bool Prerequisites(FreeplayOption o, PF2eCharacter hero, HashSet<string> chosen)
        => FreeplayOptionRequirements.Check(o, hero, chosen).All(r => r.Met);

    public static string[] Offer(FreeplayBuild build, FreeplaySlot slot, PF2eCharacter hero, int seed)
    {
        var candidates = Eligible(build, slot, hero);
        if (slot.Kind == Feature) return candidates.Select(o => o.Id).ToArray();
        var random = new Random(seed);
        for (int i = candidates.Count - 1; i > 0; i--)
        { int j = random.Next(i + 1); (candidates[i], candidates[j]) = (candidates[j], candidates[i]); }
        return candidates.Take(3).Select(o => o.Id).ToArray();
    }
}
