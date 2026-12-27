using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.Story;

/// <summary>The size of the normal box. A talk gets one size, from all its lines, before the first one shows. The text panel then
/// keeps its place; the speaker's portrait stands in a tile beside it, on the speaker's side.</summary>
public partial class DialogueBox
{
    /// <summary>The widest the text panel gets, in pixels. Longer lines wrap.</summary>
    [Export] public float MaxPanelWidth { get; set; } = 1000f;

    /// <summary>Pixels between the text panel and a portrait's tile.</summary>
    [Export] public float TileGap { get; set; } = 6f;

    /// <summary>Pixels added to the measured text, so the last letter of a row does not wrap.</summary>
    [Export] public float WidthSlack { get; set; } = 6f;

    private Control _panel = null!;

    /// <summary>The text panel's size, and the sides on which the talk shows portraits.</summary>
    private readonly record struct BoxFit(Vector2 Panel, bool Left, bool Right);

    private readonly record struct Page(string Text, StringName Variation, bool Named);

    /// <summary>The top edge of the box for <paramref name="sequence"/>, in viewport heights from the top. Null when no line shows in the normal box.</summary>
    public float? TopFor(DialogueSequence sequence)
    {
        float screen = _root.GetViewportRect().Size.Y;
        if (IsShowing) return _normal.Box.GetGlobalRect().Position.Y / screen;
        return FitFor(sequence.Lines, sequence.TextPlace) is { } fit ? (screen + _normal.Box.OffsetBottom - fit.Panel.Y) / screen : null;
    }

    private void FitBox(IReadOnlyList<DialogueLine> lines, TextPlacement? place)
    {
        if (FitFor(lines, place) is not { } fit) return;
        float left = fit.Left ? _leftTile.CustomMinimumSize.X + TileGap : 0f;
        float right = fit.Right ? _rightTile.CustomMinimumSize.X + TileGap : 0f;
        float width = left + fit.Panel.X + right;
        var box = _normal.Box;
        box.OffsetLeft = -Mathf.Round(width * 0.5f);
        box.OffsetRight = box.OffsetLeft + width;
        box.OffsetTop = box.OffsetBottom - fit.Panel.Y;
        (_panel.Position, _panel.Size) = (new Vector2(left, 0f), fit.Panel);
        (_leftTile.Position, _leftTile.Size) = (Vector2.Zero, new Vector2(_leftTile.CustomMinimumSize.X, fit.Panel.Y));
        (_rightTile.Position, _rightTile.Size) = (new Vector2(left + fit.Panel.X + TileGap, 0f), new Vector2(_rightTile.CustomMinimumSize.X, fit.Panel.Y));
    }

    private BoxFit? FitFor(IReadOnlyList<DialogueLine> lines, TextPlacement? place)
    {
        var pages = new List<Page>();
        bool left = false, right = false;
        float named = 0f, widest = 0f;
        var nameFont = _normal.Name.GetThemeFont("font");
        int nameSize = _normal.Name.GetThemeFontSize("font_size");
        foreach (var line in lines)
        {
            if ((line.TextPlace ?? place) is { IsCinema: true }) continue;
            if (FaceOf(line) is { } speaker)
            {
                left |= speaker.Side != PortraitSide.Right;
                right |= speaker.Side == PortraitSide.Right;
            }
            if (ShowsName(line)) named = Mathf.Max(named, TextFit.Width(nameFont, line.Speaker, nameSize));
            foreach (string page in PagesOf(line)) pages.Add(new Page(Plain(page), VariationOf(line), ShowsName(line)));
        }
        if (pages.Count == 0) return null;

        var margins = _panel.GetThemeStylebox("panel").GetMinimumSize();
        float nameHeight = nameFont.GetHeight(nameSize) + _column.GetThemeConstant("separation");
        foreach (var page in pages) widest = Mathf.Max(widest, TextFit.Width(FontOf(page), page.Text, SizeOf(page)));
        float width = Mathf.Min(Mathf.Max(widest, named), MaxPanelWidth - margins.X - WidthSlack);
        width = Mathf.Max(named, TextFit.Narrowest(width, HeightAt));

        var size = new Vector2(width + WidthSlack, HeightAt(width)) + margins;
        if (left || right) size.Y = Mathf.Max(size.Y, _leftTile.CustomMinimumSize.Y);
        return new BoxFit(size.Ceil(), left, right);

        float HeightAt(float at)
        {
            float most = 0f;
            foreach (var page in pages)
            {
                var font = FontOf(page);
                int fontSize = SizeOf(page);
                float row = font.GetHeight(fontSize) + _normal.Text.GetThemeConstant("line_separation", page.Variation);
                most = Mathf.Max(most, TextFit.Rows(font, page.Text, at + 1f, fontSize) * row + (page.Named ? nameHeight : 0f));
            }
            return most;
        }

        Font FontOf(Page page) => _normal.Text.GetThemeFont("normal_font", page.Variation);
        int SizeOf(Page page) => _normal.Text.GetThemeFontSize("normal_font_size", page.Variation);
    }

    /// <summary>The words of <paramref name="page"/> without markup.</summary>
    private string Plain(string page)
    {
        _normal.Text.Text = page;
        return _normal.Text.GetParsedText();
    }

    private static string[] PagesOf(DialogueLine line) =>
        line.Text.Split(PageBreak, StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);

    private static bool ShowsName(DialogueLine line) => !line.IsNarration && line.Speaker.Length > 0;

    private StringName VariationOf(DialogueLine line) => line.IsNarration ? NarrationVariation : SpeechVariation;

    /// <summary>The speaker's portraits when they have one for the line, or null.</summary>
    private SpeakerPortraits? FaceOf(DialogueLine line) =>
        !line.IsNarration && FindPortraits(line.Speaker) is { } speaker && speaker.Has(speaker.For(line.Emotion)) ? speaker : null;
}
