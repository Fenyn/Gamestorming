using Godot;

namespace Ungilded.Story;

/// <summary>The looks a line's text can ask for, each with a closing tag: [fear], [magic], [whisper], and the colours of names.
/// [crown] is for the King, Aurenthal and its laws, [faith] for Aveline, [guild] for the guilds, [arcane] for the Book of Dark Glass and the woman in white.
/// The box turns them into Godot's own BBCode. The colours and the whisper's size are in the story theme, under StoryPalette.</summary>
public partial class DialogueBox
{
    /// <summary>[fear]: how fast the letters shake, and how far, in tenths of a pixel.</summary>
    [ExportGroup("Text tags")]
    [Export] public float FearRate { get; set; } = 24f;
    [Export] public int FearLevel { get; set; } = 14;

    /// <summary>[magic]: the height of the wave in tenths of a pixel, and its speed.</summary>
    [Export] public float MagicHeight { get; set; } = 26f;
    [Export] public float MagicSpeed { get; set; } = 3f;

    private const string TagPalette = "StoryPalette";

    private static readonly string[] Names = { "crown", "faith", "guild", "arcane" };
    private static readonly string[] Tags = [ "fear", "magic", "whisper", .. Names ];

    /// <summary>The size of whispered text, a multiple of the font's 9 px grid.</summary>
    private int WhisperSize => _root.GetThemeFontSize("whisper", TagPalette);

    /// <summary><paramref name="text"/> without the story tags, for a plain label.</summary>
    public static string WithoutTags(string text)
    {
        foreach (string tag in Tags) text = text.Replace($"[{tag}]", "").Replace($"[/{tag}]", "");
        return text;
    }

    private string WithLooks(string text)
    {
        if (!text.Contains('[')) return text;
        foreach (string name in Names) text = text.Replace($"[{name}]", $"[color=#{Hex(name)}]").Replace($"[/{name}]", "[/color]");
        return text
            .Replace("[fear]", Plainly($"[shake rate={FearRate} level={FearLevel} connected=1]")).Replace("[/fear]", "[/shake]")
            .Replace("[magic]", Plainly($"[wave amp={MagicHeight} freq={MagicSpeed} connected=1]")).Replace("[/magic]", "[/wave]")
            .Replace("[whisper]", $"[font_size={WhisperSize}][color=#{Hex("whisper")}]").Replace("[/whisper]", "[/color][/font_size]");

        string Hex(string look) => _root.GetThemeColor(look, TagPalette).ToHtml(false);
        static string Plainly(System.FormattableString words) => System.FormattableString.Invariant(words);
    }

    /// <summary>The size to measure <paramref name="page"/> at: the whisper's when all of it is whispered, else <paramref name="normal"/>.</summary>
    private int SizeFor(string page, int normal) => page.StartsWith("[whisper]") && page.EndsWith("[/whisper]") ? WhisperSize : normal;
}
