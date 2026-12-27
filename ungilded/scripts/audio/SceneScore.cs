using Godot;

namespace Ungilded.Audio;

/// <summary>What plays under a place or a story beat. The files load when it starts. An empty path is silence.</summary>
[GlobalClass]
public partial class SceneScore : Resource
{
    [Export(PropertyHint.File, "*.ogg")] public string Music { get; set; } = "";
    [Export] public float MusicDb { get; set; }

    /// <summary>Seconds into the track it starts at, on a beat. The first loop is that much shorter.</summary>
    [Export] public float MusicFrom { get; set; }
    [Export(PropertyHint.File, "*.ogg")] public string Ambience { get; set; } = "";
    [Export] public float AmbienceDb { get; set; }
}
