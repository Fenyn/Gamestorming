using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.Summoning;
using PF2e.Spellcasting.Summoning.Extra;
using PF2e.Spellcasting.Sustain;

namespace Ungilded.Fx;

public enum SpellVfxPlacement { Body, Ground, Area }

/// <summary>Presentation choices only. Resolution and target eligibility come from the completed cast.</summary>
public sealed record SpellVfxProfile(string Family, SpellVfxPlacement Placement = SpellVfxPlacement.Body,
    string? DamageFamily = null, float Power = 1.4f, string? LinkFamily = null,
    bool ChainLinks = false, float LinkStepSeconds = 0.08f, string? AreaLinkFamily = null,
    bool AimFromCaster = false, string? Cast = null, string? Bolt = null, float FootprintRadius = 0,
    string? Element = null, SpellVfxProfile? Alt = null, string? Drain = null, bool Wall = false)
{
    /// <summary>The look for the caster's elemental influence, for a spell whose element is that choice. Three of
    /// the elements deal bludgeoning damage, so the damage type can't pick it.</summary>
    public SpellVfxProfile For(ICharacter? caster)
    {
        string? element = Alt == null ? null : SorcererBloodlineFeature.Get(caster)?.Choice?.Trait;
        for (var look = element == null ? null : this; look != null; look = look.Alt)
            if (look.Element == element) return look;
        return this;
    }
}

public static partial class SpellVfxCatalog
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

    /// <summary>The spell's own effect, or the default one: its shape comes from what the spell does and its
    /// colour from the caster's tradition, or from the damage type when that has a colour.</summary>
    public static SpellVfxProfile? For(SpellAction? spell, ICharacter? caster)
        => spell?.Spell == null ? null : Find(spell.SpellId) ?? Default(spell, caster);

    /// <summary>A summon plays where its creature arrives, not where the cast resolves.</summary>
    public static bool Calls(SpellAction? spell) => spell is LastingSpellCastAction
        { Behavior: SummonSpellBehavior or IllusoryCreatureBehavior or MarvelousMountBehavior or GhostlyCarrierBehavior };

    private static SpellVfxProfile Default(SpellAction spell, ICharacter? caster)
    {
        var definition = spell.Spell;
        var traditions = definition.Traditions;
        var own = caster?.Spellcasting?.PrimaryTradition;
        // A focus spell lists no tradition; it takes its caster's.
        var tradition = own is { } known && (traditions is not { Count: > 0 } || traditions.Contains(known)) ? known
            : traditions is { Count: > 0 } ? traditions[0] : SpellcastingTradition.Arcane;
        string colour = tradition.ToString().ToLowerInvariant();
        bool strikes = definition.IsDamaging || definition.DefenseType == SpellDefenseType.SpellAttack;
        if (spell.Area is { Type: not AreaType.None })
            return new("hd-" + colour + "-circle", SpellVfxPlacement.Area, strikes ? "hd-" + StrikeColour(definition, colour) + "-strike" : null,
                Cast: colour, Power: 1, FootprintRadius: 2);
        if (strikes)
        {
            string hit = StrikeColour(definition, colour);
            return new("hd-" + hit + "-strike", SpellVfxPlacement.Ground, Cast: hit, Bolt: hit == "force" ? "bolt" : hit, Power: 1);
        }
        return new("hd-" + colour + (definition.DefenseType == SpellDefenseType.None ? "-boon" : "-hex"),
            SpellVfxPlacement.Ground, Cast: colour, Power: 1);
    }

    private static string StrikeColour(SpellDefinition spell, string tradition) => !spell.IsDamaging ? tradition : spell.DamageType switch
    {
        DamageType.Fire => "fire",
        DamageType.Cold => "frost",
        DamageType.Force => "force",
        DamageType.Acid or DamageType.Poison => "acid",
        DamageType.Void => "void",
        DamageType.Bludgeoning => "earth",
        _ => tradition,
    };

    /// <summary>What a monster's hit leaves behind on the one it hit, such as venom or a hold.</summary>
    public static string? ExtraFamily(string? abilityId, ICharacter? by) => abilityId == null ? null
        : ExtraLooks.GetValueOrDefault(Ungilded.Data.CreatureSlug.Normalize(by?.CreatureStats?.SourceDefinition?.CreatureName) + ":" + abilityId)
            ?? ExtraLooks.GetValueOrDefault(abilityId);

    /// <summary>Every look one creature's hits can leave behind. creature is its slug and a colon.</summary>
    public static IEnumerable<string> ExtraFamilies(string creature) => ExtraLooks.Where(look => look.Key.StartsWith(creature)).Select(look => look.Value);

    /// <summary>True for a spell that leaves the caster's mouth. The rest leave the hand.</summary>
    public static bool FromMouth(string? spellId) => spellId is "breathe-fire" or "dragon-breath" or "vomit-swarm" or "haunting-hymn" or "cry-of-destruction";

    /// <summary>Effects for abilities that are not spells, by action id.</summary>
    public static string? AbilityFamily(string? actionId) => actionId switch
    {
        "rage" => "hd-rage",
        "lay-on-hands" => "hd-lay-on-hands",
        _ => null,
    };

    private static Dictionary<string, SpellVfxProfile> Build()
    {
        var result = new Dictionary<string, SpellVfxProfile>(StringComparer.Ordinal);
        result["fireball"] = new("hd-fireball", SpellVfxPlacement.Area, Cast: "fire", Bolt: "fire", Power: 1, FootprintRadius: 4);
        result["frostbite"] = new("hd-frostbite", SpellVfxPlacement.Ground, Cast: "frost", Power: 1);
        result["force-barrage"] = new("hd-force-shard", SpellVfxPlacement.Ground, Cast: "force", Bolt: "force", Power: 1);
        result["heal"] = new("hd-heal", SpellVfxPlacement.Ground, "hd-vitality-lash", Cast: "vitality", Power: 1);
        result["freeplay-sudden-bolt"] = new("hd-thunderstrike", SpellVfxPlacement.Ground, Cast: "storm", Power: 1);
        result["haste"] = new("hd-haste", SpellVfxPlacement.Ground, Cast: "time", Power: 1);
        SpellVfxProfile? toss = new("hd-ignition", SpellVfxPlacement.Ground, Element: "fire", Cast: "fire", Bolt: "fire", Power: 1);
        foreach (var (element, cast, bolt) in new[] { ("wood", "wood", "log"), ("water", "water", "blob"), ("metal", "metal", "spike"), ("air", "wind", "gust") })
            toss = new("hd-toss-" + element, SpellVfxPlacement.Ground, Element: element, Cast: cast, Bolt: bolt, Power: 1, AimFromCaster: true, Alt: toss);
        result["elemental-toss"] = new("hd-stone-hit", SpellVfxPlacement.Ground, Element: "earth", Cast: "earth", Bolt: "stone", Power: 1, Alt: toss);
        // Spells made from parts (tools/vfx/spells/hd/looks.txt).
        foreach (var look in Looks)
            result[look.Id == "deja-vu" ? "déjà-vu" : look.Id] = new("hd-" + look.Id, look.Area ? SpellVfxPlacement.Area : SpellVfxPlacement.Ground, Cast: look.Cast, Bolt: look.Bolt,
                Power: 1, FootprintRadius: look.Radius, AimFromCaster: look.Aimed, Drain: look.Drain, Wall: look.Wall);
        result["electric-arc"] = result["electric-arc"] with { LinkFamily = "hd-bolt-link-arc", ChainLinks = true };
        result["lightning-bolt"] = result["lightning-bolt"] with { AreaLinkFamily = "hd-bolt-link-line" };
        return result;
    }
}
