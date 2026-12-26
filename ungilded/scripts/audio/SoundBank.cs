using Godot;
using Godot.Collections;

namespace Ungilded.Audio;

/// <summary>Every sound, score and creature voice by name. Written by <c>tools/audio/build_sounds.py</c>.</summary>
[GlobalClass]
public partial class SoundBank : Resource
{
    [Export] public Dictionary<string, SoundSet> Sounds { get; set; } = new();
    [Export] public Dictionary<string, SceneScore> Scores { get; set; } = new();

    /// <summary>The voice each creature art folder has. The voice "rat" plays "hurt_rat" and "death_rat".</summary>
    [Export] public Dictionary<string, string> Voices { get; set; } = new();

    /// <summary>Kinds of magic with a "cast_" and a "spell_" sound, looked for in an effect's name in this order.</summary>
    [Export] public string[] MagicKinds { get; set; } = System.Array.Empty<string>();
}
