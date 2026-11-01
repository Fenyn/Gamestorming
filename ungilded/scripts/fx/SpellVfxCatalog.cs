using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Spellcasting.Catalog;

namespace Ungilded.Fx;

public enum SpellVfxPlacement { Body, Ground, Area }

/// <summary>Presentation choices only. Resolution and target eligibility come from the completed cast.</summary>
public sealed record SpellVfxProfile(string Family, SpellVfxPlacement Placement = SpellVfxPlacement.Body,
    string? DamageFamily = null, float Power = 1.4f, string? LinkFamily = null,
    bool ChainLinks = false, float LinkStepSeconds = 0.08f, string? AreaLinkFamily = null,
    bool AimFromCaster = false);

public static class SpellVfxCatalog
{
    private static readonly Dictionary<string, SpellVfxProfile> Profiles = Build();
    public static IEnumerable<string> SpellIds => Profiles.Keys;
    public static IEnumerable<string> Families => Profiles.Values.SelectMany(p => p.DamageFamily == null
        ? new[] { p.Family } : new[] { p.Family, p.DamageFamily }).Distinct();

    public static SpellVfxProfile? Find(string? id)
    {
        if (string.IsNullOrEmpty(id)) return null;
        string source = id.Split("-rank-", StringSplitOptions.None)[0];
        source = source switch { "preset-heal" => "heal", "freeplay-harm" => "harm", _ => source };
        source = SpellCatalog.Resolve(source) ?? source;
        return Profiles.GetValueOrDefault(source);
    }

    private static Dictionary<string, SpellVfxProfile> Build()
    {
        var result = new Dictionary<string, SpellVfxProfile>(StringComparer.Ordinal);
        void Add(string ids, string family, SpellVfxPlacement placement = SpellVfxPlacement.Body, string? damage = null)
        {
            foreach (string id in ids.Split(' ', StringSplitOptions.RemoveEmptyEntries))
                result.Add(id, new(family, placement, damage));
        }
        Add("ignition", "fire");
        Add("breathe-fire signal-skyrocket", "fire-burst", SpellVfxPlacement.Area);
        Add("electric-arc live-wire thunderstrike", "electric");
        result["electric-arc"] = result["electric-arc"] with { LinkFamily = "electric", ChainLinks = true };
        Add("frostbite", "frost");
        Add("caustic-blast puff-of-poison spider-sting goblin-pox camel-spit", "acid");
        Add("acidic-burst noxious-vapors", "acid", SpellVfxPlacement.Area);
        Add("chilling-spray", "frost", SpellVfxPlacement.Area);
        Add("briny-bolt dehydrate", "water");
        Add("telekinetic-projectile needle-darts phase-bolt force-barrage", "force");
        Add("divine-lance vitality-lash", "vitality");
        Add("void-warp harm phantom-pain", "void");
        Add("grim-tendrils", "shadow-wave", SpellVfxPlacement.Area);
        Add("daze fear befuddle enfeeble command sleep dizzying-colors charm forced-mercy agitate ill-omen", "mental");
        Add("concordant-choir haunting-hymn", "sonic", SpellVfxPlacement.Area);
        Add("sacred-beasts", "spirit");
        Add("spirit-link", "spirit-link");
        Add("gouging-claw slashing-gust gale-blast", "wind");
        Add("hydraulic-push", "water");
        Add("gust-of-wind", "wind", SpellVfxPlacement.Area);
        Add("kinetic-ram", "force");
        Add("pummeling-rubble shockwave weaken-earth", "earth", SpellVfxPlacement.Area);
        Add("timber", "earth");
        Add("tangle-vine", "growth", SpellVfxPlacement.Ground);
        Add("spout", "water", SpellVfxPlacement.Area);
        Add("scatter-scree bramble-bush mud-pit", "earth", SpellVfxPlacement.Area);
        Add("grease", "slick", SpellVfxPlacement.Area);
        Add("heal soothe stabilize rousing-splash", "healing", SpellVfxPlacement.Ground, damage: "vitality");
        Add("shield glass-shield protection mystic-armor sanctuary shielded-arm", "ward", SpellVfxPlacement.Ground);
        Add("guidance forbidding-ward take-root sure-strike fleet-step tailwind endure anticipate-peril liberating-command", "boon", SpellVfxPlacement.Ground);
        Add("runic-body runic-weapon", "runic", SpellVfxPlacement.Ground);
        Add("conductive-weapon", "electric", SpellVfxPlacement.Ground);
        Add("infuse-vitality", "vitality", SpellVfxPlacement.Ground);
        Add("wooden-fists", "growth", SpellVfxPlacement.Ground);
        Add("penumbral-shroud", "shadow-wave", SpellVfxPlacement.Ground);
        Add("hippocampus-retreat", "water", SpellVfxPlacement.Ground);
        Add("leaden-steps", "earth", SpellVfxPlacement.Ground);
        Add("bless benediction", "boon", SpellVfxPlacement.Area);
        Add("bane malediction", "shadow-wave", SpellVfxPlacement.Area);
        Add("warp-step jump", "force", SpellVfxPlacement.Ground);
        Add("blazing-bolt", "blazing-bolt");
        result["blazing-bolt"] = result["blazing-bolt"] with { LinkFamily = "fire-ray" };
        Add("blistering-invective", "blistering-invective");
        Add("fireball", "fireball", SpellVfxPlacement.Area);
        Add("splinter-volley", "splinters");
        Add("bone-spray", "bone");
        result["splinter-volley"] = result["splinter-volley"] with { AimFromCaster = true };
        result["bone-spray"] = result["bone-spray"] with { AimFromCaster = true };
        Add("noise-blast", "noise-blast", SpellVfxPlacement.Area);
        Add("lightning-bolt", "electric");
        Add("freeplay-sudden-bolt", "sudden-bolt");
        result["lightning-bolt"] = result["lightning-bolt"] with { AreaLinkFamily = "electric" };
        Add("slow", "temporal");
        Add("holy-light", "holy-light");
        Add("admonishing-ray", "admonishing-ray");
        Add("agonizing-despair", "agonizing-despair");
        Add("stupefy", "stupefy");
        Add("force-bolt", "force-bolt");
        Add("crashing-wave", "crashing-wave");
        result["crashing-wave"] = result["crashing-wave"] with { AimFromCaster = true };
        Add("sudden-blight", "sudden-blight", SpellVfxPlacement.Area);
        return result;
    }
}
