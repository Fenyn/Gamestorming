using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Freeplay;

/// <summary>The default path: the feats every hero can take from the start, first choice first.</summary>
public static class FreeplayDefaults
{
    private static readonly Dictionary<string, string[]> Path = new()
    {
        [""] = ["battle-medicine", "intimidating-glare", "cat-fall", "powerful-leap", "pickpocket",
            "bon-mot", "titan-wrestler", "stifle-flames", .. Presets.SkillFeats.All.Select(row => row.Id).Where(id => id.StartsWith("assurance-")),
            "dual-weapon-warrior-dedication", "dual-thrower", "toughness", "fleet", "incredible-initiative"],
        ["player"] = ["sudden-charge", "reactive-shield-fighter", "vicious-swing-fighter", "bastion-dedication", "disarming-block"],
        ["elara"] = ["nimble-dodge", "tumble-behind-swashbuckler", "mobility"],
        ["tharr"] = ["healing-hands", "cantrip-expansion", "bastion-dedication", "disarming-block"],
        ["arkus"] = ["sudden-charge", "raging-intimidation", "shake-it-off", "wounded-rage"],
        ["aldric"] = ["defensive-advance", "desperate-prayer", "divine-grace", "divine-health", "mercy-body", "security", "bastion-dedication", "disarming-block"],
        ["josen"] = ["tiger-stance", "crane-stance", "stunning-blows", "guarded-movement"],
        ["grub"] = ["reach-spell", "poison-resistance"],
        ["hazel"] = ["root-to-life", "divine-disharmony", "enhanced-familiar", "familiar", "esoteric-warden"],
        ["sera"] = ["cantrip-expansion", "force-fang"],
        ["wynn"] = ["reach-spell", "well-versed"],
        ["vasska"] = ["mental-buffer", "cantrip-expansion", "psi-strikes"],
        ["hilde"] = ["reinforce-eidolon", "alacritous-action"],
        ["thistle"] = ["hunted-shot", "twin-takedown", "hunters-aim", "quick-draw", "disrupt-prey", "scouts-warning"],
        ["raven"] = ["flashy-dodge", "extravagant-parry", "tumble-behind-swashbuckler", "charmed-life", "unbalancing-finisher"],
    };

    public static IEnumerable<string> Options => Path.Values.SelectMany(ids => ids);

    /// <summary>The first eligible option on the hero's path, then on any default path, then the first eligible one.</summary>
    public static FreeplayOption? Suggest(string heroId, IReadOnlyList<FreeplayOption> eligible)
        => Path.GetValueOrDefault(FreeplayRoster.ClassId(heroId), []).Concat(Path[""]).Select(id => eligible.FirstOrDefault(o => o.Id == id))
            .FirstOrDefault(option => option != null) ?? eligible.FirstOrDefault(o => FreeplayUnlocks.Starters.Contains(o.Id)) ?? eligible.FirstOrDefault();
}
