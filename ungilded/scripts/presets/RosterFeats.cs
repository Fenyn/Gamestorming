using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Rules;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;

namespace Ungilded.Presets;

/// <summary>Authored class-feat selections. These use chosen-feat slots, never Free Archetype slots.
/// Each factory creates a character-owned feature; resolving a build again cannot duplicate it.</summary>
public static class RosterFeats
{
    public sealed record Pick(int Level,string Id);
    public static readonly IReadOnlyDictionary<string,Pick[]> Tracks = new Dictionary<string,Pick[]>
    {
        ["player"] = [new(1,"sudden-charge"),new(2,"lunge"),new(4,"shielded-stride"),new(6,"reflexive-shield"),new(8,"quick-shield-block"),new(10,"intimidating-strike")],
        ["elara"] = [new(1,"nimble-dodge"),new(2,"mobility"),new(4,"dread-striker"),new(6,"gang-up"),new(8,"opportune-backstab"),new(10,"sly-striker")],
        ["tharr"] = [new(2,"healing-hands"),new(6,"steady-spellcasting"),new(10,"reach-spell")],
        ["fenwick"] = [new(2,"cantrip-expansion"),new(6,"steady-spellcasting"),new(10,"reach-spell")],
        ["arkus"] = [new(1,"sudden-charge"),new(6,"reactive-strike"),new(8,"renewed-vigor")],
        ["aldric"] = [new(2,"divine-grace"),new(6,"reactive-strike"),new(10,"quick-shield-block")],
        ["spore"] = [new(2,"basic-lesson"),new(6,"steady-spellcasting"),new(10,"reach-spell")],
        ["josen"] = [new(2,"stunning-blows"),new(6,"guarded-movement"),new(10,"stand-still")],
        ["thistle"] = [new(2,"hunters-aim"),new(6,"scouts-warning"),new(10,"deadly-aim")],
        ["grub"] = [new(2,"poison-resistance"),new(6,"steady-spellcasting"),new(10,"reach-spell")],
        ["oskar"] = [new(2,"cantrip-expansion"),new(6,"steady-spellcasting"),new(10,"reach-spell")],
        ["hazel"] = [new(1,"root-to-life"),new(6,"esoteric-warden"),new(10,"sympathetic-vulnerabilities")],
        ["sera"] = [new(2,"force-fang"),new(6,"reactive-strike"),new(10,"cantrip-expansion")],
        ["wynn"] = [new(2,"well-versed"),new(6,"steady-spellcasting"),new(10,"reach-spell")],
        ["vasska"] = [new(2,"mental-buffer"),new(6,"steady-spellcasting"),new(10,"psi-strikes")],
        ["raven"] = [new(2,"tumble-behind-swashbuckler"),new(6,"combination-finisher"),new(10,"precise-finisher")],
        ["hilde"] = [new(2,"reinforce-eidolon"),new(6,"eidolons-retort"),new(10,"alacritous-action")],
        ["flick"] = [new(2,"cantrip-expansion"),new(6,"steady-spellcasting"),new(10,"reach-spell")],
    };
    /// <summary>The lessons besides Life that Basic Lesson can teach. Each grants a hex and a spell for the familiar.</summary>
    public static readonly string[] Lessons = ["lesson-dreams", "lesson-elements", "lesson-protection", "lesson-vengeance"];

    private static readonly Dictionary<string, (string Hex, string Spell)> LessonGrants = new()
    {
        ["basic-lesson"] = ("life-boost", "spirit-link"), ["lesson-dreams"] = ("veil-of-dreams", "sleep"),
        ["lesson-elements"] = ("elemental-betrayal", "breathe-fire"), ["lesson-protection"] = ("blood-ward", "mystic-armor"),
        ["lesson-vengeance"] = ("needle-of-vengeance", "phantom-pain"),
    };

    /// <summary>The spell the witch's lesson adds to the spells it can prepare, or null.</summary>
    public static string? LessonSpell(ICharacter c) => LessonGrants.FirstOrDefault(lesson => Has(c, lesson.Key)).Value.Spell;

    public static bool Has(ICharacter c,string id) => c.Features?.ActiveFeatures.Any(f=>f.FeatureId.Replace('_','-')==id)==true;
    public static void Apply(PF2eCharacter c)
    {
        if (!Tracks.TryGetValue(c.Id,out var picks)) return;
        foreach (var pick in picks.Where(p=>p.Level<=c.Stats.Level))
        {
            if (c.Features.ChosenFeats.Any(f=>f.Feature.FeatureId.Replace('_','-')==pick.Id)) continue;
            var feature=Build(pick.Id);
            c.Features.AddChosenFeat(new LeveledFeature { Level=pick.Level,Feature=feature });
        }
        for (int level=1; level<=c.Stats.Level; level++)
            if (Ungilded.Freeplay.FreeplayOptions.DefaultFeature(c.Id,level) is { } standing && !Has(c,standing.FeatureId))
                c.Features.AddChosenFeat(new LeveledFeature { Level=level,Feature=standing });
        c.Features.ResolveAndGrantFeatures();
    }
    public static CharacterFeature Build(string id)
    {
        CharacterFeature f=id switch
        {
            "healing-hands"=>ClericFeatCatalog.Create("healing-hands"),
            "sudden-charge"=>new SuddenChargeFeature(), "lunge"=>new LungeFeature(),
            "shielded-stride"=>new ShieldedStrideFeature(), "reflexive-shield"=>new ReflexiveShieldFeature(),
            "intimidating-strike"=>new IntimidatingStrikeFeature(), "nimble-dodge"=>new NimbleDodgeFeature(),
            "steady-spellcasting"=>new SteadySpellcastingFeature(),
            "cantrip-expansion"=>new CantripExpansionFeature(FeatCantrips.Choices),
            "reach-spell"=>new ReachSpellFeature(), "renewed-vigor"=>new RenewedVigorFeature(),
            "tumble-behind-swashbuckler"=>new TumbleBehindFeature(), "mobility"=>new MobilityFeature(), "dread-striker"=>new DreadStrikerFeature(),
            "gang-up"=>new GangUpFeature(), "opportune-backstab"=>new OpportuneBackstabFeature(),
            "sly-striker"=>new SlyStrikerFeature(), "reactive-strike"=>new ReactiveStrikeFeature(),
            "youre-next"=>new YoureNextFeature(),
            "quick-shield-block"=>new QuickShieldBlockFeature(),
            "scouts-warning"=>new ScoutsWarningFeature(),
            "raging-intimidation"=>new PF2e.RuleEvents.Features.RagingIntimidationFeature(),
            "second-wind"=>new PF2e.RuleEvents.Features.SecondWindFeature(),
            "divine-grace"=>new DivineGraceFeat(), "stand-still"=>new StandStillFeat(),
            _=>new RosterFeatRules(id),
        };
        f.FeatureId=id=="gang-up"?GangUpFeature.Id:id; f.DisplayName=Name(id); f.Category=FeatureCategory.ClassFeat;
        f.Description=Descriptions[id];
        f.LevelRequirement=MinimumLevel(id);
        if (RosterFeatAction.Ids.Contains(id)) f.GrantedActions.Add(new RosterFeatAction(id));
        if (LessonGrants.TryGetValue(id, out var lesson)) f.GrantedActions.Add(ClassActions.Create(lesson.Hex));
        if (id=="force-fang") f.GrantedActions.Add(new ClassAction(ClassActions.All.Single(a=>a.Id==id)));
        return f;
    }
    public static string Name(string id) => id switch
    {
        "tumble-behind-swashbuckler"=>"Tumble Behind", "basic-lesson"=>"Basic Lesson (Life)",
        "lesson-dreams"=>"Basic Lesson (Dreams)", "lesson-elements"=>"Basic Lesson (Elements)",
        "lesson-protection"=>"Basic Lesson (Protection)", "lesson-vengeance"=>"Basic Lesson (Vengeance)",
        "youre-next"=>"You're Next",
        "hunters-aim"=>"Hunter's Aim", "scouts-warning"=>"Scout's Warning", "eidolons-retort"=>"Eidolon's Retort",
        _=>System.Globalization.CultureInfo.InvariantCulture.TextInfo.ToTitleCase(id.Replace('-',' ')),
    };
    public static int MinimumLevel(string id) => id switch
    {
        "healing-hands" or "sudden-charge" or "nimble-dodge" or "youre-next" or "tumble-behind-swashbuckler" or "root-to-life" or "well-versed" or "mental-buffer" or "reach-spell"=>1,
        "shielded-stride" or "dread-striker" or "guarded-movement" or "stand-still" or "scouts-warning" or "psi-strikes"=>4,
        "steady-spellcasting" or "reactive-strike" or "reflexive-shield" or "gang-up" or "sympathetic-vulnerabilities" or "combination-finisher" or "precise-finisher" or "eidolons-retort"=>6,
        "renewed-vigor"=>8,
        "quick-shield-block" or "opportune-backstab" or "sly-striker" or "deadly-aim"=>8,
        "certain-strike"=>10, _=>2,
    };
    private static readonly Dictionary<string,string> Descriptions=new()
    {
        ["nimble-dodge"]="Reaction when a creature attacks you: gain +2 circumstance AC against that attack. Requires you to be neither encumbered nor blinded.",
        ["sudden-charge"]="Two actions: Stride up to twice your Speed, then make a melee Strike against a foe in reach. You can use only one flourish action each turn.",
        ["lunge"]="One action: make a melee weapon Strike with 5 feet of extra reach for that Strike.",
        ["shielded-stride"]="With your shield raised, Stride up to half your Speed without triggering movement reactions. You can instead Fly or Swim if you have that movement type.",
        ["reflexive-shield"]="While your shield is raised, its circumstance bonus to AC also applies to your Reflex saves. If you have Shield Block, damage from a Reflex save can trigger it regardless of damage type.",
        ["intimidating-strike"]="Two actions: make a melee Strike. If it hits and deals damage, the target becomes frightened 1, or frightened 2 on a critical hit.",
        ["mobility"]="When you Stride half your Speed or less, that movement does not trigger reactions.",
        ["dread-striker"]="Frightened enemies are off-guard against your attacks.",
        ["gang-up"]="You and an ally can flank a foe within both your melee reaches without standing on opposite sides. Other flanking requirements still apply.",
        ["opportune-backstab"]="Reaction when an ally hits a foe within your melee reach with a melee attack: make a Strike against that foe.",
        ["sly-striker"]="Strikes against foes that are not off-guard deal 1d6 extra precision damage with agile or finesse melee weapons, or ranged weapons. This increases to 2d6 at level 14.",
        ["reactive-strike"]="Reaction when a foe within your melee reach moves, uses a manipulate action, or makes a ranged attack: make a melee Strike without a multiple attack penalty. A critical hit disrupts a triggering manipulate action.",
        ["divine-grace"]="Reaction before you roll a save against a spell: gain +2 circumstance to that save.",
        ["stand-still"]="Reaction when an adjacent foe moves: make a melee Strike. A critical hit disrupts that movement.",
        ["tumble-behind-swashbuckler"]="After you successfully Tumble Through a foe, that foe is off-guard against your next attack before the end of your turn.",
        ["youre-next"]="Reaction when you reduce an enemy to 0 HP: Demoralize another foe within 60 feet with a +2 circumstance bonus.",
        ["raging-intimidation"]="You can Demoralize while raging, despite its concentrate trait.",
        ["second-wind"]="Gain Rage temporary HP during recovery. When that Rage ends, become fatigued until 10 minutes of rest.",
        ["renewed-vigor"]="One action while raging: gain temporary HP equal to half your level plus your Constitution modifier, or your level plus that modifier if you made an attack action this turn. These temporary HP last until your rage ends.",
        ["hunters-aim"]="Two actions: make a ranged Strike against your hunted prey with +2 circumstance to the attack roll. The Strike ignores lesser cover and concealment.",
        ["deadly-aim"]="One action: make a ranged Strike against your hunted prey at -2 to hit and +4 circumstance damage. The damage bonus increases to +6 at level 11 and +8 at level 15.",
        ["root-to-life"]="One or two actions: stabilize an adjacent dying ally at 0 HP. The ally remains unconscious. With two actions, also roll a DC 10 flat check to end each kind of persistent damage on it.",
        ["psi-strikes"]="Free action immediately after casting a spell or using Unleash Psyche: your wielded weapon deals 1d6 extra force damage until the end of this turn, or until your unleashed psyche subsides. Once per turn.",
        ["quick-shield-block"]="At the start of each turn, gain one extra reaction usable only to Shield Block.",
        ["healing-hands"]="Heal uses d10s instead of d8s, including variable-action casts.",
        ["steady-spellcasting"]="When a reaction would disrupt your spellcasting, a DC 15 flat check prevents disruption.",
        ["cantrip-expansion"]="Prepare two additional cantrips each day, or add two cantrips to your spontaneous repertoire.",
        ["reach-spell"]="One action: your next spell's range increases by 30 feet; touch becomes 30 feet. An intervening action loses this benefit.",
        ["basic-lesson"]="You learn the hex Life Boost and can prepare Spirit Link. Your focus pool increases by 1, to a maximum of 3.",
        ["lesson-dreams"]="You learn the hex Veil of Dreams and can prepare Sleep. Your focus pool increases by 1, to a maximum of 3.",
        ["lesson-elements"]="You learn the hex Elemental Betrayal and can prepare Breathe Fire. Your focus pool increases by 1, to a maximum of 3.",
        ["lesson-protection"]="You learn the hex Blood Ward and can prepare Mystic Armor. Your focus pool increases by 1, to a maximum of 3.",
        ["lesson-vengeance"]="You learn the hex Needle of Vengeance and can prepare Phantom Pain. Your focus pool increases by 1, to a maximum of 3.",
        ["force-fang"]="You learn Force Fang, a conflux spell: one action, 1d4+1 force damage to a foe in your melee reach, with no attack roll. Your focus pool increases by 1.",
        ["reinforce-eidolon"]="One action: your eidolon gains +1 status AC and saves, and resistance to all damage equal to half your spell rank (minimum 1), until your next turn. Replaces Boost Eidolon.",
        ["eidolons-retort"]="Your eidolon gains a reaction: a melee Strike against a foe in its reach that moves, uses a manipulate action, or makes a ranged attack. It ignores multiple attack penalties and disrupts a manipulate action on a critical hit.",
        ["alacritous-action"]="Your eidolon's Speed increases by 10 feet.",
        ["mental-buffer"]="Resist mental damage equal to half your level (minimum 1), or your level while Unleash Psyche is active.",
        ["poison-resistance"]="Poison resistance equal to half your level, and +1 status to saves against poison.",
        ["well-versed"]="+1 circumstance to saves against auditory, illusion, linguistic, sonic or visual effects.",
        ["stunning-blows"]="A Flurry that damages its single target forces a Fortitude save against class DC: failure Stunned 1, critical failure Stunned 3. Incapacitation applies.",
        ["guarded-movement"]="+4 circumstance AC against reactions triggered by your movement.",
        ["combination-finisher"]="Finishers use MAP -4/-8, or -3/-6 with an agile weapon.",
        ["precise-finisher"]="Confident Finisher failure deals full precision damage instead of half.",
        ["scouts-warning"]="Before rolling Perception, Stealth, or Survival for initiative, warn allies visually or audibly. Allies that perceive the warning gain +1 circumstance to initiative, or +2 while you Scout.",
        ["sympathetic-vulnerabilities"]="Personal antithesis also affects non-humanoid creatures of exactly the same kind as your exploited target.",
        ["esoteric-warden"]="Successful Exploit Vulnerability wards your AC against the next attack and your next save from that creature (+1 status, +2 on a critical success). Once per creature per day; exploiting again ends the previous ward.",
    };
}
