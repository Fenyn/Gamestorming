using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Ungilded.Data;

/// <summary>One referenced pack record: an equipment slug, a feat slug, or a condition name.</summary>
public sealed class ManifestEntry
{
    [JsonPropertyName("id")] public string Id { get; set; } = "";
    [JsonPropertyName("modes")] public List<string> Modes { get; set; } = new();
    [JsonPropertyName("sources")] public List<string> Sources { get; set; } = new();
}

/// <summary>One referenced pack creature, addressed by pack folder and file slug.</summary>
public sealed class ManifestCreature
{
    [JsonPropertyName("pack")] public string Pack { get; set; } = "";
    [JsonPropertyName("slug")] public string Slug { get; set; } = "";
    [JsonPropertyName("name")] public string Name { get; set; } = "";
    [JsonPropertyName("modes")] public List<string> Modes { get; set; } = new();
}

public sealed class ManifestRequired
{
    [JsonPropertyName("equipment")] public List<ManifestEntry> Equipment { get; set; } = new();
    [JsonPropertyName("creatures")] public List<ManifestCreature> Creatures { get; set; } = new();
    [JsonPropertyName("conditions")] public List<ManifestEntry> Conditions { get; set; } = new();
}

public sealed class ManifestDisplay
{
    [JsonPropertyName("feats")] public List<ManifestEntry> Feats { get; set; } = new();
}

/// <summary>
/// The pack records the release content references, as written to engineering/content-manifest.json.
/// Required entries must load. Display entries only feed card text and may be absent.
/// </summary>
public sealed class ContentManifest
{
    [JsonPropertyName("version")] public int Version { get; set; }
    [JsonPropertyName("required")] public ManifestRequired Required { get; set; } = new();
    [JsonPropertyName("display")] public ManifestDisplay Display { get; set; } = new();

    public static ContentManifest Parse(string json) =>
        JsonSerializer.Deserialize<ContentManifest>(json)
        ?? throw new InvalidDataException("The content manifest is empty.");
}

/// <summary>Result of checking a manifest against the loaded content.</summary>
public sealed class ContentReport
{
    public bool ManifestFound { get; init; }
    public int Checked { get; init; }
    public IReadOnlyList<string> MissingRequired { get; init; } = Array.Empty<string>();
    public IReadOnlyList<string> MissingDisplay { get; init; } = Array.Empty<string>();
    public double Milliseconds { get; init; }

    public bool Ok => MissingRequired.Count == 0;

    /// <summary>One message that lists every missing required ID, or an empty string when none is missing.</summary>
    public string ErrorMessage => MissingRequired.Count == 0
        ? ""
        : $"Missing required content ({MissingRequired.Count}): {string.Join(", ", MissingRequired)}. "
          + "Check the pack folder and the content manifest.";
}
