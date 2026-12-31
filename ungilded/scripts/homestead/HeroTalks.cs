using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using Godot;
using Ungilded.Story;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>What the heroes at home say when the player talks to them: one line a talk, in the order of the file, round and round.</summary>
public sealed class HeroTalks
{
    private readonly Dictionary<string, string[]> _lines;
    private readonly Dictionary<string, int> _next = new();

    private HeroTalks(Dictionary<string, string[]> lines) => _lines = lines;

    /// <summary>Read the lines by hero id. <see cref="HeroSchedules.Anyone"/> speaks for heroes who are not in the file.</summary>
    public static HeroTalks Parse(string json) =>
        new(JsonSerializer.Deserialize<Dictionary<string, string[]?>>(json)!.ToDictionary(hero => hero.Key, hero => hero.Value?.Where(line => !string.IsNullOrWhiteSpace(line)).ToArray() ?? []));

    public bool Has(string hero) => LinesOf(hero).Length > 0;

    /// <summary>What the hero has to say now, or nothing.</summary>
    public TalkEntry[] Now(string hero, string name)
    {
        var lines = LinesOf(hero);
        if (lines.Length == 0) return [];
        var line = new DialogueLine { Speaker = name, Text = lines[_next.GetValueOrDefault(hero) % lines.Length] };
        return [new TalkEntry { Sequence = new DialogueSequence { Id = $"home_{hero}", Lines = [line] } }];
    }

    /// <summary>The hero has said their line.</summary>
    public void Turn(string hero) => _next[hero] = _next.GetValueOrDefault(hero) + 1;

    private string[] LinesOf(string hero) => _lines.GetValueOrDefault(hero) ?? _lines.GetValueOrDefault(HeroSchedules.Anyone) ?? [];
}
