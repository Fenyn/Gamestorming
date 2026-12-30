using System.Linq;
using Godot;
using Godot.Collections;

namespace Ungilded.Story;

/// <summary>Which edge of the dialogue box a speaker's portrait sits on.</summary>
public enum PortraitSide
{
    Left,
    Right,
}

/// <summary>
/// One speaker's portrait animations and where the box shows them. Each <see cref="Emotion"/> names
/// two animations in <see cref="Frames"/>: one while its text types out and one while it waits.
/// </summary>
[GlobalClass]
public partial class SpeakerPortraits : Resource
{
    /// <summary>Matches <see cref="DialogueLine.Speaker"/> exactly.</summary>
    [Export] public string Speaker { get; set; } = "";

    [Export] public PortraitSide Side { get; set; } = PortraitSide.Left;

    /// <summary>Mirror the art so the face turns toward the centre of the box.</summary>
    [Export] public bool FlipH { get; set; }

    [Export] public SpriteFrames? Frames { get; set; }

    /// <summary>Animation per emotion while the line waits. Neutral is the fallback.</summary>
    [Export] public Dictionary<Emotion, StringName> Resting { get; set; } = new();

    /// <summary>Animation per emotion while its text types out. Falls back to the resting one.</summary>
    [Export] public Dictionary<Emotion, StringName> Talking { get; set; } = new();

    /// <summary>Overlay frames per accessory id, with the same animation names as <see cref="Frames"/>.</summary>
    [Export] public Dictionary<StringName, SpriteFrames> Accessories { get; set; } = new();

    /// <summary>The still face the hero has everywhere in Freeplay, for every mood.</summary>
    public static SpeakerPortraits OfHero(string name, StringName hero) => Still(name, UI.UnitPortraits.For(hero, ""));

    /// <summary>The still faces of everyone who speaks in <paramref name="lines"/>.</summary>
    /// <param name="heroes">The hero id of a speaker who is a hero.</param>
    /// <param name="folders">The sprite folder of any other speaker. It comes first.</param>
    public static Array<SpeakerPortraits> OfTalk(DialogueSequence lines, Dictionary<string, StringName> heroes, Dictionary<string, string> folders)
    {
        var faces = new Array<SpeakerPortraits>();
        foreach (string name in lines.Lines.Select(line => line.Speaker).Distinct())
            if (folders.TryGetValue(name, out var folder)) faces.Add(Still(name, UI.UnitPortraits.For("", folder)));
            else if (heroes.TryGetValue(name, out var hero)) faces.Add(OfHero(name, hero));
        return faces;
    }

    private static SpeakerPortraits Still(string name, Texture2D? face)
    {
        var frames = new SpriteFrames();
        if (face != null) frames.AddFrame("default", face);
        return new SpeakerPortraits { Speaker = name, Frames = frames, Resting = new() { [Emotion.Neutral] = "default" } };
    }

    public StringName For(Emotion emotion) =>
        Resting.TryGetValue(emotion, out var name) && !string.IsNullOrEmpty(name) ? name
        : Resting.TryGetValue(Emotion.Neutral, out var neutral) ? neutral : "";

    public StringName TalkingFor(Emotion emotion) =>
        Talking.TryGetValue(emotion, out var name) && !string.IsNullOrEmpty(name) ? name : For(emotion);

    /// <summary>True when <paramref name="animation"/> exists in <see cref="Frames"/>.</summary>
    public bool Has(StringName animation) => Frames?.HasAnimation(animation) == true;
}
