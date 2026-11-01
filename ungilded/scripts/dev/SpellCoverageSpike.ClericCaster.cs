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
        string deity = spell.SpellId is "sudden-shift" or "touch-of-obedience" or "swear-oath" or "hurtling-stone" ? "droskar"
            : spell.SpellId is "cry-of-destruction" or "scholarly-recollection" or "magics-vessel" or "protectors-sacrifice" ? "nethys" : "aveline";
        var hero = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "tharr", Deity = deity,
            Doctrine = "cloistered-cleric", OffHand = FreeplaySymbols.SelectionId }, CasterLevel);
        hero.TeamId = 1; return hero;
    }
}
