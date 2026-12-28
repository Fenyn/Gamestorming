using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Rules;

public sealed record ClassActionSpec(string Id, string Name, string Class, int Cost, int Range,
    bool Ally, int Focus, string Description, bool OpeningStrike = false)
{
    /// <summary>False for a shortcut that only the AI uses; the player has ordinary commands for it.</summary>
    public bool PlayerListed { get; init; } = true;
    /// <summary>True when the action takes an ally or a foe.</summary>
    public bool AnyTarget { get; init; }
}

public static class ClassActions
{
    /// <summary>Granted by a feat or a later class feature, not by the class itself.</summary>
    internal static readonly IReadOnlySet<string> GrantedLater = new HashSet<string> 
        { "lay-on-hands", "shields-of-the-spirit", "life-boost", "blood-ward", "veil-of-dreams", "needle-of-vengeance", "elemental-betrayal", "rage", "force-fang", "primal-roar", ContagiousIdea.Id, ContagiousIdea.Amped };

    /// <summary>The feature a hero needs for an action the class does not give everyone, or null.</summary>
    internal static string? GrantedBy(string id) => id switch
    {
        "lay-on-hands" or "shields-of-the-spirit" => id,
        "life-boost" => "basic-lesson",
        "blood-ward" => "lesson-protection", "veil-of-dreams" => "lesson-dreams",
        "needle-of-vengeance" => "lesson-vengeance", "elemental-betrayal" => "lesson-elements",
        ContagiousIdea.Id or ContagiousIdea.Amped => ContagiousIdea.Id,
        _ => null,
    };

    internal static ClassAction Create(string id) => new(All.Single(action => action.Id == id));


    public static readonly IReadOnlyList<ClassActionSpec> All = new ClassActionSpec[]
    {
        new("rage","Rage","Barbarian",1,0,false,0,"Rage for up to 1 minute. Gain temporary HP and instinct damage; agile weapons halve the bonus. Quick-Tempered permits free Rage when rolling initiative."),
        new("lay-on-hands","Lay on Hands","Champion",1,1,true,1,"Restore 6 HP per spell rank to a living creature. An ally other than you also gains +2 status AC for 1 round. An undead foe takes 1d6 vitality damage per rank with a basic Fortitude save, and -2 status AC on a failure. Costs 1 Focus Point.") { AnyTarget = true },
        new("shields-of-the-spirit","Shields of the Spirit","Champion",1,0,false,1,"Raise your shield. While it stays raised, allies in your 15-foot aura gain +1 status AC, and a foe that attacks one of them takes 1d4 spirit damage. Costs 1 Focus Point."),
        new("clinging-ice","Clinging Ice","Witch",1,6,false,0,"Hex: 1d4 cold damage per spell rank, basic Reflex save. On a failure the foe also takes -5 feet to its Speeds while you Sustain the hex, or -10 on a critical failure. One hex each turn."),
        new("life-boost","Life Boost","Witch",1,6,true,1,"Grant an ally fast healing equal to twice your spell rank for four turns. Costs 1 Focus Point."),
        new("blood-ward","Blood Ward","Witch",1,6,true,1,"Hex: name a kind of creature. The target gains +1 status to AC and saves against that kind while you Sustain the hex, up to 1 minute. Costs 1 Focus Point."),
        new("veil-of-dreams","Veil of Dreams","Witch",1,6,false,1,"Hex: Will save. On a success the foe takes -1 status to Perception, attacks and Will while you Sustain the hex, up to 1 minute. On a failure it also needs a DC 5 flat check for each concentrate action. Costs 1 Focus Point."),
        new("needle-of-vengeance","Needle of Vengeance","Witch",1,6,false,1,"Hex: name yourself or an ally. Each time the foe uses a hostile action against that creature, it takes 2 mental damage per spell rank with a basic Will save. Sustain up to 1 minute. Costs 1 Focus Point."),
        new("elemental-betrayal","Elemental Betrayal","Witch",1,6,false,1,"Hex: choose an element. The foe gains weakness 2 to it while you Sustain the hex, up to 1 minute. The weakness rises by 1 at 3rd rank and every 2 ranks after. Costs 1 Focus Point."),
        new("flurry-of-blows","Flurry of Blows","Monk",1,1,false,0,"Make two unarmed Strikes against one foe or two. Two hits on one foe count as one damage total for resistances and weaknesses. One flourish per turn.", OpeningStrike: true),
        new("hunt-prey","Hunt Prey","Ranger",1,24,false,0,"Designate prey. Your first hit against your prey each round adds 1d8 precision damage."),
        new("cornucopia","Cornucopia","Druid",2,0,false,1,"Hold a horn of food for 10 minutes, with one piece per spell rank. A creature next to you, or you, can use 1 action to eat. Each piece restores 1d6+4 HP. Costs 1 Focus Point."),
        new("weapon-trance","Weapon Trance","Oracle",1,0,false,1,"Enter your battle revelation: martial weapon proficiency equals simple weapon proficiency. Lasts one minute. Costs 1 Focus Point."),
        new("spellstrike","Spellstrike","Magus",2,1,false,0,"Cast a spell that takes 1 or 2 actions and make a melee Strike. The Strike's result is also the spell's attack result. A spell with a save is lost if the Strike critically fails. Counts as two attacks. Discharges Spellstrike.", OpeningStrike: true),
        new("dimensional-assault","Dimensional Assault","Magus",1,24,false,1,"Teleport up to half your Speed to a square in reach of a foe, then Strike that foe. The range is your full Speed at 9th level. Recharges Spellstrike. Costs 1 Focus Point.", OpeningStrike: true),
        new("force-fang","Force Fang","Magus",1,1,false,1,"Deal 1d4+1 force damage to a foe in your melee reach, with no attack roll. Add 1d4+1 for every 2 spell ranks. Recharges Spellstrike. Costs 1 Focus Point."),
        new("recharge-spellstrike","Recharge Spellstrike","Magus",1,0,false,0,"Concentrate to recharge Spellstrike."),
        new("arcane-cascade","Arcane Cascade","Magus",1,0,false,0,"Stance: your melee Strikes deal 1 more force damage and you resist 1 damage from spells. Both become 2 at 7th level. If you cast a spell this turn, the damage can take a type that spell deals."),
        new("exploit-vulnerability","Exploit Vulnerability","Thaumaturge",1,24,false,0,"Check Esoteric Lore against a level DC. On a success, choose the foe's highest weakness or a personal antithesis of 2 + half your level. On a failure you get the antithesis. On a critical failure you are off-guard until your next turn. Once per round."),
        new("chalice","Drink from Chalice","Thaumaturge",1,1,true,0,"You or an ally drinks. A sip gives temporary HP equal to your level, at least 3, until the end of your next turn. Draining restores 3 HP per level, and the chalice then gives only sips for 10 minutes. Once per round."),
        new("lingering-composition","Lingering Composition","Bard",0,0,false,1,"Once per turn, check Performance against a level DC before your anthem. Success makes it last 3 rounds (4 on a critical success), and failure refunds the Focus Point."),
        new("courageous-anthem","Courageous Anthem","Bard",1,0,false,0,"A composition cantrip: allies within 60 feet gain +1 status to attacks, damage and saves against fear until your next turn."),
        new("act-together","Act Together","Summoner",0,0,false,0,"Take an action or activity of 1 to 3 actions with one body, then a single action with the other at no extra cost. Once per turn. Press again to cancel."),
        new("act-together-arc","Act Together","Summoner",2,6,false,0,"Cast Electric Arc on one foe while your eidolon Strikes that foe in its reach. Once per turn.") { PlayerListed = false },
        new("eidolon-strike","Eidolon Strike","Summoner",1,24,false,0,"Your eidolon Strikes a foe in its reach with its stone fist, spending your shared actions and MAP."),
        new("eidolon-jab","Eidolon Jab","Summoner",1,24,false,0,"Your eidolon Strikes a foe in its reach with an agile jab for 1d6 damage."),
        new("advanced-weaponry","Eidolon Slash","Summoner",1,24,false,0,"Your eidolon Strikes with its stone fist and deals slashing damage. Granted by Advanced Weaponry."),
        new("beasts-charge","Beast's Charge","Summoner",2,24,false,0,"Your eidolon Strides twice, then Strikes. It gains +1 circumstance to the attack if it ends at least 20 feet away and moves in a straight line."),
        new("eidolon-advance","Eidolon Advance","Summoner",1,24,false,0,"Your eidolon Strides toward the chosen foe using your shared actions.") { PlayerListed = false },
        new("primal-roar","Primal Roar","Summoner",2,0,false,0,"Your eidolon roars and Demoralizes each enemy that can hear it with one Intimidation check. It takes no penalty for language."),
        new("evolution-surge","Evolution Surge","Summoner",2,0,false,1,"Your eidolon gains one evolution of your choice for one minute. Costs 1 Focus Point."),
        new("manifest-eidolon","Manifest Eidolon","Summoner",3,0,false,0,"Your eidolon appears in an open space next to you and can then take one action. If it is already manifested, it leaves instead."),
        new("boost-eidolon","Boost Eidolon","Summoner",1,0,false,0,"Your eidolon's Strikes gain +2 status damage per weapon damage die until your next turn."),
        new("unleash-psyche","Unleash Psyche","Psychic",0,0,false,0,"After casting a spell on your previous turn, unleash for two turns. Psychic spells gain twice their rank in damage; afterward become Stupefied 1 for two turns."),
        new("calculate-threats","Calculate Threats","Psychic",1,0,false,0,"While your psyche is unleashed, gain +2 circumstance to AC and Reflex saves until your next turn."),
        new("amped-message","Amped Message","Psychic",1,24,true,1,"An ally who can hear you Strides or Steps as a reaction. From 4th rank it can Strike, Shove or Trip instead. Costs 1 Focus Point."),
        new("amped-daze","Amped Daze","Psychic",2,24,false,1,"Silent Whisper psi cantrip: mental damage, basic Will save. On a failure the foe first gains weakness 1 to mental damage, or 3 on a critical failure, and -1 status to Will saves. Costs 1 Focus Point."),
        new(ForbiddenThought.Id,"Forbidden Thought","Psychic",2,6,false,0,"Lock one of a foe's actions. If the foe uses it on its next turn, it takes 1d6 mental damage plus 1d6 per spell rank, basic Will save. The foe is then immune for 1 minute."),
        new(ForbiddenThought.Amped,"Amped Forbidden Thought","Psychic",2,6,false,1,"Forbidden Thought, and a foe that fails its save is also stunned 1. Costs 1 Focus Point."),
        new(ContagiousIdea.Id,"Contagious Idea","Psychic",2,6,false,0,"Plant a pleasant or a terrifying thought in a creature, then in a second one within 30 feet of the first.") { AnyTarget = true },
        new(ContagiousIdea.Amped,"Amped Contagious Idea","Psychic",2,6,false,1,"Contagious Idea, and the thought can spread to a third creature. A pleasant thought gives twice the temporary HP. Costs 1 Focus Point.") { AnyTarget = true },
        new("braggarts-boast","Braggart's Boast","Swashbuckler",1,6,false,0,"Demoralize a foe. A success also gives you panache. An ordinary failure gives it until the end of your next turn."),
        new("confident-finisher","Confident Finisher","Swashbuckler",1,1,false,0,"Spend Panache on a finesse Strike with 2d6 precision damage (3d6 at level 5, 4d6 at 9). Failure deals half the precision damage. No more attacks this turn.", OpeningStrike: true),
    };
    public static IEnumerable<ClassActionSpec> For(string name) => All.Where(a => a.Class == name);
    public static string Description(string name) => string.Join("\n", For(name).Where(a => a.PlayerListed).Select(a => $"{a.Name}: {a.Description}"));
}
