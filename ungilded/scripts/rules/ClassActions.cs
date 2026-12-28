using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Rules;

public sealed record ClassActionSpec(string Id, string Name, string Class, int Cost, int Range,
    bool Ally, int Focus, string Description, bool OpeningStrike = false);

public static class ClassActions
{
    /// <summary>Granted by a feat or a later class feature, not by the class itself.</summary>
    internal static readonly IReadOnlySet<string> GrantedLater = new HashSet<string> { "life-boost", "rage", "force-fang", "primal-roar" };

    public static readonly IReadOnlyList<ClassActionSpec> All = new ClassActionSpec[]
    {
        new("rage","Rage","Barbarian",1,0,false,0,"Rage for up to 1 minute. Gain temporary HP and instinct damage; agile weapons halve the bonus. Quick-Tempered permits free Rage when rolling initiative."),
        new("lay-on-hands","Lay on Hands","Champion",1,1,true,1,"Heal a living ally 6 HP per spell rank and grant +2 status AC until your next turn. Costs 1 Focus Point."),
        new("clinging-ice","Clinging Ice","Witch",1,6,false,0,"Hex: 1d4 cold per spell rank, basic Reflex save. One hex each turn."),
        new("life-boost","Life Boost","Witch",1,6,true,1,"Grant an ally fast healing equal to twice your spell rank for four turns. Costs 1 Focus Point."),
        new("flurry-of-blows","Flurry of Blows","Monk",1,1,false,0,"Make two unarmed Strikes with normal multiple attack penalties. One flourish per turn.", OpeningStrike: true),
        new("hunt-prey","Hunt Prey","Ranger",1,24,false,0,"Designate prey. Your first hit against your prey each round adds 1d8 precision damage."),
        new("cornucopia","Cornucopia","Druid",3,1,true,1,"Heal an ally 1d6+4, heightened by 1d6+4 each spell rank. Costs 1 Focus Point."),
        new("weapon-trance","Weapon Trance","Oracle",1,0,false,1,"Enter your battle revelation: martial weapon proficiency equals simple weapon proficiency. Lasts one minute. Costs 1 Focus Point."),
        new("spellstrike","Spellstrike: Ignition","Magus",2,1,false,0,"Deliver Ignition with a melee Strike, using the Strike's attack roll for both. Counts as two attacks for MAP. Discharges Spellstrike.", OpeningStrike: true),
        new("dimensional-assault","Dimensional Assault","Magus",1,24,false,1,"Teleport up to half your Speed to a square in reach of a foe, then Strike that foe. The range is your full Speed at 9th level. Recharges Spellstrike. Costs 1 Focus Point.", OpeningStrike: true),
        new("force-fang","Force Fang","Magus",1,1,false,1,"Deal 1d4+1 force damage to a foe in your melee reach, with no attack roll. Add 1d4+1 for every 2 spell ranks. Recharges Spellstrike. Costs 1 Focus Point."),
        new("recharge-spellstrike","Recharge Spellstrike","Magus",1,0,false,0,"Concentrate to recharge Spellstrike."),
        new("arcane-cascade","Arcane Cascade","Magus",1,0,false,0,"Stance: your melee Strikes deal 1 more force damage and you resist 1 damage from spells. Both become 2 at 7th level. If you cast a spell this turn, the damage can take a type that spell deals."),
        new("exploit-vulnerability","Exploit Vulnerability","Thaumaturge",1,6,false,0,"Check Esoteric Lore against a level DC. On a failure or better, your Strikes against the foe apply weakness 2 + half your level."),
        new("chalice","Drink from Chalice","Thaumaturge",1,1,true,0,"Drain your chalice to heal an ally 3 HP per level. It refreshes after ten minutes."),
        new("lingering-composition","Lingering Composition","Bard",0,0,false,1,"Once per turn, check Performance against a level DC before your anthem. Success makes it last 3 rounds (4 on a critical success), and failure refunds the Focus Point."),
        new("courageous-anthem","Courageous Anthem","Bard",1,0,false,0,"A composition cantrip: allies within 60 feet gain +1 status to attacks, damage and saves against fear until your next turn."),
        new("act-together","Act Together","Summoner",2,6,false,0,"Cast Electric Arc on one foe while your eidolon Strikes that foe in its reach. Once per turn."),
        new("eidolon-strike","Eidolon Strike","Summoner",1,24,false,0,"Your eidolon Strikes a foe in its reach with its stone fist, spending your shared actions and MAP."),
        new("eidolon-jab","Eidolon Jab","Summoner",1,24,false,0,"Your eidolon Strikes a foe in its reach with an agile jab for 1d6 damage."),
        new("advanced-weaponry","Eidolon Slash","Summoner",1,24,false,0,"Your eidolon Strikes with its stone fist and deals slashing damage. Granted by Advanced Weaponry."),
        new("beasts-charge","Beast's Charge","Summoner",2,24,false,0,"Your eidolon Strides twice, then Strikes. It gains +1 circumstance to the attack if it ends at least 20 feet away and moves in a straight line."),
        new("eidolon-advance","Eidolon Advance","Summoner",1,24,false,0,"Your eidolon Strides toward the chosen foe using your shared actions."),
        new("primal-roar","Primal Roar","Summoner",2,0,false,0,"Your eidolon roars and Demoralizes each enemy that can hear it with one Intimidation check. It takes no penalty for language."),
        new("evolution-surge","Evolution Surge","Summoner",2,0,false,1,"Your eidolon gains a +20-foot status bonus to Speed for one minute. Costs 1 Focus Point."),
        new("manifest-eidolon","Manifest Eidolon","Summoner",3,0,false,0,"Your eidolon appears in an open space next to you. It can then take one action."),
        new("boost-eidolon","Boost Eidolon","Summoner",1,0,false,0,"Your eidolon's Strikes gain +2 status damage per weapon damage die until your next turn."),
        new("unleash-psyche","Unleash Psyche","Psychic",0,0,false,0,"After casting a spell on your previous turn, unleash for two turns. Psychic spells gain twice their rank in damage; afterward become Stupefied 2 for two turns."),
        new("amped-daze","Amped Daze","Psychic",2,24,false,1,"Silent Whisper psi cantrip: mental damage, basic Will save. Your amp increases its damage. Costs 1 Focus Point."),
        new("braggarts-boast","Braggart's Boast","Swashbuckler",1,6,false,0,"Demoralize a foe. A successful Intimidation check grants Panache, enabling finishers."),
        new("confident-finisher","Confident Finisher","Swashbuckler",1,1,false,0,"Spend Panache on a finesse Strike with 2d6 precision damage (3d6 at level 5, 4d6 at 9). Failure deals half the precision damage. No more attacks this turn.", OpeningStrike: true),
    };
    public static IEnumerable<ClassActionSpec> For(string name) => All.Where(a => a.Class == name);
    public static string Description(string name) => string.Join("\n", For(name).Select(a => $"{a.Name}: {a.Description}"));
}
