using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Spellcasting;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SpellCoverageSpike
{
    private static PF2eCharacter? ClericCaster(SpellCastAction spell)
    {
        if (!spell.Spell.IsFocusSpell || !ClericDomainCatalog.AllIds.Any(id => ClericDomainCatalog.Create(id).InitialSpell.SpellId == spell.SpellId)) return null;
        string deity = spell.SpellId is "sudden-shift" or "deaths-call" or "whispering-quiet" or "appearance-of-wealth" ? "nevarine" : spell.SpellId is "touch-of-obedience" or "swear-oath" or "hurtling-stone" ? "castavel"
            : spell.SpellId is "cry-of-destruction" or "scholarly-recollection" or "magics-vessel" or "protectors-sacrifice" ? "thessora"
            : spell.SpellId is "unimpeded-stride" or "overstuff" or "athletic-rush" ? "jorrimund"
            : spell.SpellId is "pushing-gust" or "vibrant-thorns" or "agile-feet" or "tidal-surge" ? "ruvene"
            : spell.SpellId is "creative-splash" or "soothing-words" ? "haldrim" : "aveline";
        var hero = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "tharr", Deity = deity,
            Doctrine = "cloistered-cleric", OffHand = FreeplaySymbols.SelectionId }, CasterLevel);
        hero.TeamId = 1; return hero;
    }
}
