using System.Linq;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    public bool EmblazonArmament(string heroId, string slot)
    {
        var hero = Heroes.FirstOrDefault(h => h.Id == heroId);
        if (hero == null || Run.Defeated || Run.Drafts.Count > 0 || Run.Current != null && !Run.CurrentResolved || !CanAct(hero)
            || FreeplayEmblazon.Item(hero, slot) is not { } item || !EmblazonArmamentRules.CanPrepare(hero, item)) return false;
        var time = EmblazonArmamentRules.PreparationTime;
        var resting = BeginIdleRest(hero);
        AdvanceClock(time); AdvanceEquipmentTime(time);
        bool prepared = EmblazonArmamentRules.Prepare(hero, item, time, Heroes);
        EndIdleRest(resting, time);
        Notice = prepared ? $"{hero.Name} emblazoned {item.ItemName}" : "Preparation interrupted";
        Capture(); return prepared;
    }
}
