using System.Linq;
using Ungilded.Rules;
using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Combat;

internal static class AbilityBadges
{
    internal static string For(ICharacter actor, string id)
    {
        if (id == "inspiring-marshal-stance")
            return StanceState.IsIn(actor, id) ? "Active" : "";
        var feats=FeatEncounter.State(actor);
        if (id=="reach-spell" && ReachSpellRules.IsPending(actor)) return "Ready";
        if (id=="psi-strikes" && feats.PsiUsed) return "Spent";
        if (id=="reinforce-eidolon" && feats.Reinforced) return "Active";
        if (WayfarerFeature.Find(actor) == null) return "";
        var state = WayfarerFeature.State(actor);
        string status = id switch
        {
            "spellstrike" => state.SpellstrikeReady ? "Ready" : "Spent",
            "recharge-spellstrike" when state.SpellstrikeReady => "Ready",
            "arcane-cascade" when ArcaneCascadeFeature.IsActive(actor) => "Active",
            "act-together" when state.ActTogetherUsed => "Spent",
            "rage" when state.Raging => "Active",
            "weapon-trance" when state.WeaponTrance => "Active",
            "hunt-prey" when state.Prey != null => "Marked",
            "chalice" when state.ChaliceDrained => "Spent",
            "confident-finisher" => state.FinisherUsed ? "Spent" : state.Panache ? "Panache" : "No Panache",
            "unleash-psyche" => state.PsycheTurns > 0 ? "Active" : state.PsycheRecovery > 0 ? "Recovering" : "",
            _ => "",
        };
        int focus = ClassActions.All.FirstOrDefault(a => a.Id == id)?.Focus ?? 0;
        return status.Length > 0 ? status : focus > 0 ? $"{focus} Focus" : "";
    }
}
