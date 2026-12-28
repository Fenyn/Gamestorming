using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Ungilded.Data;

/// <summary>
/// Which Pathfinder content the game may use. The game ships under the ORC licence, so a pack entry counts only when its
/// publication names that licence. The tester build (tools/release/tester_build.py) applies the same rule to the files it copies.
/// Pf2e.Core still implements some feats and spells of the older Open Game License; the lists below keep them out of the game.
/// </summary>
public static class OpenContent
{
    private const string OpenLicence = "ORC";
    /// <summary>A file without this text names no other licence, so it needs no closer look.</summary>
    private const string OtherLicence = "\"OGL\"";

    private static readonly HashSet<string> RemovedFeats = new()
    {
        "advanced-weaponry", "agile-shield-grip", "ancestral-blood-magic", "battle-assessment", "blessed-blood-sorcerer",
        "command-undead", "counterspell-spontaneous", "detonating-spell", "devoted-guardian", "devrins-dazzling-diversion",
        "divine-emissary", "dragging-strike", "eidolons-opportunity", "elemental-evolution", "elemental-explosion",
        "energetic-resonance", "everstand-stance", "everstand-strike", "false-faith", "fanes-fourberie", "farabellus-flip",
        "ghost-wrangler", "inured-to-alchemy", "knock-sense", "magical-trickster", "masquerade-of-seasons-stance", "minor-magic",
        "pain-tolerance", "pirouette", "prayer-touched-weapon", "reinforce-eidolon", "resilient-mind", "shield-wall",
        "slice-and-swipe", "spell-parry", "stellas-stab-and-snag", "syncretism", "undying-conviction", "united-assault",
    };

    private static readonly HashSet<string> RemovedSpells = new()
    {
        "admonishing-ray", "agonizing-despair", "blastback", "blazing-armory", "bone-spray", "brine-dragon-bile",
        "buoyant-bubbles", "burrow-ward", "cauterize-wounds", "cave-fangs", "clad-in-metal", "cleanse-air",
        "cloud-dragons-cloak", "conductive-weapon", "coral-scourge", "deep-breath", "dehydrate", "detect-metal",
        "dive-and-breach", "draw-moisture", "eat-fire", "elemental-absorption", "elemental-annihilation-wave",
        "elemental-counter", "elemental-zone", "exploding-earth", "falsify-heat", "fireproof", "flourishing-flora", "fold-metal",
        "gentle-breeze", "glass-shield", "helpful-wood-spirits", "illuminate", "instant-armor", "instant-pottery",
        "interposing-earth", "lotus-walk", "magnetic-acceleration", "magnetic-attraction", "magnetic-repulsion", "needle-darts",
        "noxious-metals", "pave-ground", "pillar-of-water", "propulsive-breeze", "root-reading", "rousing-splash", "rubble-step",
        "sand-form", "scrying-ripples", "shielded-arm", "signal-skyrocket", "slashing-gust", "soothing-blossoms",
        "splinter-volley", "take-root", "tempest-cloak", "thermal-remedy", "timber", "tremor-signs", "tremorsense",
        "voice-on-the-breeze", "wall-of-shrubs", "waterproof", "weaken-earth", "weave-wood", "wooden-double", "wooden-fists",
    };

    /// <summary>Text in the creature files that names the publisher's world. tester_build.py makes the same changes.</summary>
    private static readonly (string From, string To)[] OwnWords =
    [
        (", such as Erastil's favored weapon,", ","),
        ("Darklands spider venom", "underground spider venom"),
    ];

    /// <summary>Hosts offer some feats under an id that names the class.</summary>
    private const string FighterSuffix = "-fighter";

    public static bool AllowsFeat(string id) =>
        !RemovedFeats.Contains(id.EndsWith(FighterSuffix) ? id[..^FighterSuffix.Length] : id);

    public static bool AllowsSpell(string? id)
    {
        if (string.IsNullOrEmpty(id)) return true;
        string spell = id.Split("-rank-")[0];
        return !RemovedSpells.Contains(PF2e.Spellcasting.Catalog.SpellCatalog.Resolve(spell) ?? spell);
    }

    /// <summary>Whether the text of a pack file names the open licence for its own entry.</summary>
    public static bool Allows(string json)
    {
        if (!json.Contains(OtherLicence)) return true;
        using var doc = JsonDocument.Parse(json);
        return Licence(doc.RootElement) == OpenLicence;
    }

    /// <summary>The creature file without the items of the other licence that its entry carries, or null when the creature
    /// itself is under that licence. An item that also exists as open equipment is swapped for that one.</summary>
    public static string? Creature(string json, string equipmentFolder)
    {
        foreach (var (from, to) in OwnWords) json = json.Replace(from, to);
        if (!json.Contains(OtherLicence)) return json;
        var root = JsonNode.Parse(json)!;
        if (Licence(root) != OpenLicence) return null;
        if (root["items"] is not JsonArray items) return json;
        for (int i = items.Count - 1; i >= 0; i--)
        {
            var item = items[i]!;
            if (Licence(item) != "OGL") continue;
            if (OpenVersion(item, equipmentFolder) is { } open) items[i] = open;
            else items.RemoveAt(i);
        }
        return root.ToJsonString();
    }

    private static JsonNode? OpenVersion(JsonNode item, string equipmentFolder)
    {
        string slug = ((string?)item["name"] ?? "").ToLowerInvariant().Replace(' ', '-').Replace("'", "");
        string file = Path.Combine(equipmentFolder, slug + ".json");
        if (!File.Exists(file)) return null;
        string json = File.ReadAllText(file);
        if (!Allows(json)) return null;
        var open = JsonNode.Parse(json)!;
        open["_id"] = item["_id"]?.DeepClone();
        return open;
    }

    private static string? Licence(JsonNode entry) =>
        (string?)(entry["system"]?["details"]?["publication"] ?? entry["system"]?["publication"])?["license"];

    private static string? Licence(JsonElement entry)
    {
        if (!entry.TryGetProperty("system", out var system)) return null;
        if (!(system.TryGetProperty("details", out var details) && details.ValueKind == JsonValueKind.Object
                && details.TryGetProperty("publication", out var publication))
            && !system.TryGetProperty("publication", out publication)) return null;
        return publication.TryGetProperty("license", out var licence) ? licence.GetString() : null;
    }
}
