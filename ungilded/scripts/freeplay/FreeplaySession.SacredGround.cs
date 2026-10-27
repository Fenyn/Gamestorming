using System.Linq;
using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    public bool CanUseSacredGround(string heroId, SacredGroundKind kind = SacredGroundKind.None)
    {
        var caster = Heroes.FirstOrDefault(hero => hero.Id == heroId);
        if (caster == null || Progress.Run == null || Run.Defeated || Run.Drafts.Count > 0 || Run.Current != null && !Run.CurrentResolved
            || Heroes.Any(hero => EncounterRuntime.Of(hero) != Exploration)) return false;
        if (kind == SacredGroundKind.None) kind = SacredGroundActivity.AvailableKinds(caster);
        return SacredGroundActivity.CanBegin(caster, kind) && Heroes.Any(hero => hero.Health.CurrentHP < hero.Health.MaxHP && SacredGroundActivity.Heals(kind, hero));
    }
    public bool UseSacredGround(string heroId, SacredGroundKind kind = SacredGroundKind.None)
    {
        if (!CanUseSacredGround(heroId, kind)) return false;
        var caster = Heroes.Single(hero => hero.Id == heroId);
        if (kind == SacredGroundKind.None) kind = SacredGroundActivity.AvailableKinds(caster);
        // The map has one party stop and no tactical board. Gather before beginning the fixed area.
        var stop = caster.GridPosition;
        foreach (var hero in Heroes) { hero.GridPosition = stop; hero.AltitudeFeet = 0; }
        using var activity = SacredGroundActivity.Begin(Exploration, caster, kind);
        if (activity == null) return false;
        AdvanceClock(SacredGroundActivity.PrayerTime); AdvanceEquipmentTime(SacredGroundActivity.PrayerTime);
        activity.Advance(SacredGroundActivity.PrayerTime, Heroes);
        if (!activity.Interrupted)
        {
            AdvanceClock(SacredGroundActivity.GroundTime); AdvanceEquipmentTime(SacredGroundActivity.GroundTime);
            activity.Advance(SacredGroundActivity.GroundTime, Heroes);
        }
        if (Heroes.All(hero => hero.Health.CurrentHP <= 0)) Run.Defeated = true;
        Notice = activity.Interrupted ? "Prayer interrupted" : $"Sacred Ground · {activity.Healing.Sum(result => result.Amount)} HP restored";
        Capture(); return activity.Completed;
    }
}
