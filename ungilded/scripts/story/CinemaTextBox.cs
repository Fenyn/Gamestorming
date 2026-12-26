using System;
using Godot;

namespace Ungilded.Story;

/// <summary>
/// The small dialogue panel of a cutscene. It is as large as its text up to a width, and stands where a
/// <see cref="TextPlacement"/> puts it. <see cref="DialogueBox"/> fills it, types the text and takes the input.
/// </summary>
public partial class CinemaTextBox : PanelContainer
{
    /// <summary>Pixels kept free at the sides, and above and below, where the letterbox bars lie.</summary>
    [Export] public Vector2 ScreenMargin { get; set; } = new(48f, 48f);

    /// <summary>Pixels added to the measured text, so the last letter of a row does not wrap.</summary>
    [Export] public float WidthSlack { get; set; } = 6f;

    public Label NameLabel { get; private set; } = null!;
    public RichTextLabel Text { get; private set; } = null!;
    public Control Mark { get; private set; } = null!;
    public PortraitView Portrait { get; private set; } = null!;

    private Control _frame = null!;
    private TextPlacement? _place;
    private Viewport _screen = null!;

    public override void _Ready()
    {
        NameLabel = GetNode<Label>("%CinemaName");
        Text = GetNode<RichTextLabel>("%CinemaText");
        Mark = GetNode<Control>("%CinemaMark");
        Portrait = GetNode<PortraitView>("%CinemaPortrait");
        _frame = GetNode<Control>("%CinemaFrame");
        _screen = GetViewport();
        _screen.SizeChanged += Fit;
        MinimumSizeChanged += Arrange;
    }

    public override void _ExitTree() => _screen.SizeChanged -= Fit;

    public void Place(TextPlacement place, bool portrait)
    {
        _place = place;
        _frame.Visible = portrait;
    }

    /// <summary>Size the box to the text it holds and put it in its place.</summary>
    public void Fit()
    {
        if (_place == null || !Visible) return;
        var screen = GetViewportRect().Size;
        float room = Mathf.Min(screen.X * _place.MaxWidth, screen.X - ScreenMargin.X * 2f) - WidthBesideText() - WidthSlack;
        var font = Text.GetThemeFont("normal_font");
        int size = Text.GetThemeFontSize("normal_font_size");
        string text = Text.GetParsedText();
        float width = Mathf.Min(font.GetMultilineStringSize(text, HorizontalAlignment.Left, -1, size).X, room);
        int rows = Rows(font, text, width + 1f, size);
        // Rows of like length: the narrowest box that needs no more rows.
        float step = width * 0.02f, least = width * 0.5f;
        if (rows > 1)
            while (width - step > least && Rows(font, text, width - step, size) == rows) width -= step;
        float height = rows * (font.GetHeight(size) + Text.GetThemeConstant("line_separation"));
        Text.CustomMinimumSize = new Vector2(width + WidthSlack, height).Ceil();
        Arrange();
    }

    /// <summary>The panel's own margins, the portrait and the caret.</summary>
    private float WidthBesideText()
    {
        bool named = NameLabel.Visible;
        Text.CustomMinimumSize = Vector2.Zero;
        NameLabel.Visible = false;
        float width = GetCombinedMinimumSize().X;
        NameLabel.Visible = named;
        return width;
    }

    private static int Rows(Font font, string text, float width, int size) =>
        Math.Max(1, Mathf.RoundToInt(font.GetMultilineStringSize(text, HorizontalAlignment.Left, width, size).Y / font.GetHeight(size)));

    private void Arrange()
    {
        if (_place == null) return;
        var screen = GetViewportRect().Size;
        var size = GetCombinedMinimumSize();
        var last = (screen - ScreenMargin - size).Max(ScreenMargin);
        var at = _place.Spot == TextSpot.Free
            ? (screen * _place.At - size * 0.5f).Clamp(ScreenMargin, last)
            : ScreenMargin + (last - ScreenMargin) * _place.Share;
        Size = size;
        Position = at.Round();
    }
}
