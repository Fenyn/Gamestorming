using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Combat;

/// <summary>Stable authored priorities by ability identity. Zero keeps an action in overflow.</summary>
internal static class SignatureAbilities
{
    private static readonly Dictionary<string, int> Priorities = new()
    {
        ["lay-on-hands"] = 10, ["shields-of-the-spirit"] = 10, ["blood-ward"] = 20, ["veil-of-dreams"] = 20, ["needle-of-vengeance"] = 20, ["elemental-betrayal"] = 20, ["clinging-ice"] = 10, ["life-boost"] = 20,
        ["flurry-of-blows"] = 10, ["hunt-prey"] = 10, ["cornucopia"] = 10,
        ["spellstrike"] = 10, ["recharge-spellstrike"] = 20, ["dimensional-assault"] = 30,
        ["act-together"] = 10, ["eidolon-strike"] = 20, ["eidolon-advance"] = 30,
        ["weapon-trance"] = 10, ["exploit-vulnerability"] = 10, ["chalice"] = 20,
        ["courageous-anthem"] = 10, ["lingering-composition"] = 20,
        ["amped-daze"] = 10, ["amped-message"] = 15, ["shatter-mind"] = 15, ["amped-shatter-mind"] = 15, ["contagious-idea"] = 15, ["unleash-psyche"] = 20, ["calculate-threats"] = 20,
        ["braggarts-boast"] = 10, ["confident-finisher"] = 20,
        ["preset-heal"] = 10, ["force-bolt"] = 10,
    };

    /// <summary>Every sorcerer bloodline's initial focus spell, by Core id.</summary>
    private static readonly HashSet<string> BloodlineFocus = PF2e.RuleEvents.Features.SorcererBloodlineCatalog.Ids
        .Select(PF2e.RuleEvents.Features.SorcererBloodlineCatalog.Get)
        .Select(bloodline => bloodline.InitialFocusSpellId).Where(id => !string.IsNullOrEmpty(id)).ToHashSet();

    internal static int Priority(string id)
    {
        string baseId = BaseId(id);
        return BloodlineFocus.Contains(baseId) ? 10 : Priorities.GetValueOrDefault(baseId);
    }

    internal static string BaseId(string id)
    {
        int rank = id.LastIndexOf("-rank-", System.StringComparison.Ordinal);
        if (rank >= 0) id = id[..rank];
        return id;
    }
}
