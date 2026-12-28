using System.Collections.Generic;
using Ungilded.Knowledge;
using Godot;

namespace Ungilded.UI;

/// <summary>A species' journal fields as labelled values in columns. Known values read in body ink,
/// unknown ones ("AC ?") dim. Shared by the combat journal and the outpost bestiary. A render with
/// the same number of facts updates the labels in place, so a running <see cref="Pulse"/> survives it.</summary>
public partial class JournalFactsGrid : GridContainer
{
    /// <summary>Seconds of one swing of a pulse, to the focus colour or back.</summary>
    [Export] public float PulseSeconds { get; set; } = 0.25f;

    /// <summary>How many times a pulse swings to the focus colour and back.</summary>
    [Export] public int PulseRepeats { get; set; } = 2;

    /// <summary>Above 0, the facts keep to one line each and stand in one row when that fits this
    /// width, else in two columns. 0 leaves the columns as authored.</summary>
    [Export] public float FitWidth { get; set; }

    /// <summary>The light behind a flashed fact: its strength at the start, and how far it reaches past the words.</summary>
    [Export] public float FlashStrength { get; set; } = 0.28f;
    [Export] public float FlashGrow { get; set; } = 4f;

    /// <summary>Each fact as a column: its name small and dim, its value big under it.</summary>
    [Export] public bool Stacked { get; set; }
    [Export] public int StackedSize { get; set; } = 27;
    [Export] public float CaptionHeight { get; set; } = 22f;

    /// <summary>Leave out the facts nobody knows yet. A fact left out keeps its index.</summary>
    [Export] public bool KnownOnly { get; set; }

    /// <summary>At least one fact shows.</summary>
    public bool AnyShown { get; private set; }

    private readonly List<string> _captions = new();
    private readonly Dictionary<int, (Color Colour, float Left)> _flashes = new();

    private const string FontColor = "font_color";
    private const string FontColorOverride = "theme_override_colors/font_color";

    private IReadOnlyList<JournalFact> _facts = System.Array.Empty<JournalFact>();

    /// <summary>Draw the same facts again, after a setting changed.</summary>
    public void Refresh() => Render(_facts);

    public void Render(IReadOnlyList<JournalFact> facts)
    {
        _facts = facts;
        if (GetChildCount() != facts.Count)
        {
            foreach (var child in GetChildren())
            {
                RemoveChild(child);
                child.QueueFree();
            }
            foreach (var _ in facts)
            {
                var added = new Label
                {
                    AutowrapMode = FitWidth > 0 ? TextServer.AutowrapMode.Off : TextServer.AutowrapMode.WordSmart,
                    SizeFlagsHorizontal = SizeFlags.ExpandFill,
                    MouseFilter = MouseFilterEnum.Ignore,
                };
                if (Stacked) Stack(added);
                AddChild(added);
            }
        }
        _captions.Clear();
        AnyShown = false;
        for (int i = 0; i < facts.Count; i++)
        {
            var label = GetChild<Label>(i);
            var (caption, value) = facts[i].Split();
            _captions.Add(caption);
            label.Text = Stacked ? facts[i].Known ? value[(value.LastIndexOf(' ') + 1)..] : CreatureFacts.Unknown
                : facts[i].Wide ? JournalFact.BreakAtCommas(facts[i].Text) : facts[i].Text;
            label.ThemeTypeVariation = !facts[i].Known ? ThemeNames.HintLabel : Stacked ? ThemeNames.EmphasisLabel : "";
            label.Visible = facts[i].Known || !KnownOnly;
            AnyShown |= label.Visible;
        }
        if (FitWidth > 0) FitColumns();
    }

    /// <summary>The width that keeps every fact shown on one line of its own.</summary>
    public float LineWidth
    {
        get
        {
            float widest = 0;
            foreach (var child in GetChildren())
                if (child is Label { Visible: true } label)
                    widest = Mathf.Max(widest, label.GetThemeFont("font").GetStringSize(label.Text, HorizontalAlignment.Left, -1, label.GetThemeFontSize("font_size")).X);
            return Mathf.Ceil(widest) + 1;
        }
    }

    private void Stack(Label label)
    {
        label.AddThemeFontSizeOverride("font_size", StackedSize);
        label.AddThemeStyleboxOverride("normal", new StyleBoxEmpty { ContentMarginTop = CaptionHeight });
        label.Draw += () =>
        {
            var font = GetThemeFont("font", "Label");
            int size = GetThemeFontSize("font_size", "Label");
            if (label.GetIndex() < _captions.Count)
                label.DrawString(font, new Vector2(0, font.GetAscent(size)), _captions[label.GetIndex()], HorizontalAlignment.Left, -1, size, UiColors.TextDim);
        };
    }

    private void FitColumns()
    {
        float width = GetThemeConstant("h_separation") * (GetChildCount() - 1);
        foreach (var child in GetChildren()) width += ((Control)child).GetCombinedMinimumSize().X;
        Columns = width <= FitWidth ? Mathf.Max(1, GetChildCount()) : 2;
    }

    /// <summary>Light the back of fact <paramref name="index"/> once, fading over one swing of a pulse to the focus colour and back.
    /// Nothing in the layout moves. False when there is no such fact.</summary>
    public bool Flash(int index, Color colour)
    {
        if (index < 0 || index >= GetChildCount()) return false;
        _flashes[index] = (colour, 1f);
        QueueRedraw();
        return true;
    }

    public override void _Process(double delta)
    {
        if (_flashes.Count == 0) return;
        foreach (int index in new List<int>(_flashes.Keys))
        {
            var (colour, left) = _flashes[index];
            left -= (float)delta / Mathf.Max(0.01f, PulseSeconds * 2f);
            if (left > 0 && index < GetChildCount()) _flashes[index] = (colour, left);
            else _flashes.Remove(index);
        }
        QueueRedraw();
    }

    public override void _Draw()
    {
        foreach (var (index, (colour, left)) in _flashes)
            if (index < GetChildCount() && GetChild(index) is Control fact)
                DrawRect(new Rect2(fact.Position, fact.Size).Grow(FlashGrow), colour with { A = FlashStrength * left });
    }

    /// <summary>Swing the text colour of fact <paramref name="index"/> to the focus colour and back.
    /// The text does not change. False when there is no such fact.</summary>
    public bool Pulse(int index)
    {
        if (index < 0 || index >= GetChildCount() || GetChild(index) is not Label label) return false;
        label.RemoveThemeColorOverride(FontColor);
        var rest = label.GetThemeColor(FontColor);
        label.AddThemeColorOverride(FontColor, rest);
        var tween = label.CreateTween();
        for (int i = 0; i < PulseRepeats; i++)
        {
            tween.TweenProperty(label, FontColorOverride, UiColors.Focus, PulseSeconds);
            tween.TweenProperty(label, FontColorOverride, rest, PulseSeconds);
        }
        tween.TweenCallback(Callable.From(() => label.RemoveThemeColorOverride(FontColor)));
        return true;
    }
}
