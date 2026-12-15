using System.Linq;
using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    private bool CanConfigureFaith() => Progress.Run != null && !Run.Defeated && Run.Drafts.Count == 0
        && (Run.Current == null || Run.CurrentResolved) && Heroes.All(hero => EncounterRuntime.Of(hero) == Exploration);
    public bool CanUseFalseFaith(string heroId, string deityId)
    {
        var actor = Heroes.FirstOrDefault(h => h.Id == heroId);
        var alternate = FreeplaySymbols.Deities.FirstOrDefault(d => d.DefinitionId == deityId);
        return CanConfigureFaith() && actor != null && CanAct(actor) && FalseFaithPrayer.CanBegin(actor, alternate!);
    }
    public bool UseFalseFaith(string heroId, string deityId)
    {
        if (!CanUseFalseFaith(heroId, deityId)) return false;
        var actor = Heroes.Single(h => h.Id == heroId); var alternate = FreeplaySymbols.Deities.Single(d => d.DefinitionId == deityId);
        using var prayer = FalseFaithPrayer.Begin(Exploration, actor, alternate);
        if (prayer == null) return false;
        var resting = BeginIdleRest(actor);
        AdvanceClock(FalseFaithPrayer.RequiredTime); AdvanceEquipmentTime(FalseFaithPrayer.RequiredTime);
        prayer.Advance(FalseFaithPrayer.RequiredTime);
        EndIdleRest(resting, FalseFaithPrayer.RequiredTime);
        if (prayer.Completed)
        {
            actor.BuildChoices.DivinePrayerDeityId = deityId;
            actor.BuildChoices.DivineFocusDeityId = FreeplaySymbols.Equip(actor, deityId) ? deityId : null;
        }
        Notice = prayer.Completed ? $"False Faith · {alternate.DisplayName}" : "Prayer interrupted";
        Capture(); return prayer.Completed;
    }
    public bool SelectDivinePresentation(string heroId, string deityId, bool useSymbol, bool usePrayer)
    {
        if (!CanConfigureFaith()) return false;
        var actor = Heroes.FirstOrDefault(h => h.Id == heroId);
        if (actor == null || !ReligiousSymbolRules.PermitsDeity(actor, deityId) || useSymbol && !FreeplaySymbols.CanEquip(actor, deityId)) return false;
        if (useSymbol && !FreeplaySymbols.Equip(actor, deityId)) return false;
        actor.BuildChoices.DivinePrayerDeityId = usePrayer ? deityId : null;
        actor.BuildChoices.DivineFocusDeityId = useSymbol ? deityId : null;
        Capture(); return true;
    }
}
