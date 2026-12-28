using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>The words in the tray: the two names, the result and the damage. As the tray closes, the result and the
/// damage shrink into their places in the finished line, the roller's name slides to its own, and the rest of the line
/// fades in round them, the action's name in front included.</summary>
public partial class RollTray
{
    /// <summary>The sizes the result and the damage step through as the tray closes, and the one they come in at.</summary>
    [ExportGroup("Words")]
    [Export] public int[] WordSizes { get; set; } = { 45, 36, 27 };
    [Export] public int PopSize { get; set; } = 54;
    [Export] public float WordPopSeconds { get; set; } = 0.06f;
    [Export] public float NumberPopSeconds { get; set; } = 0.05f;
    /// <summary>The widest result at the first size, beside damage and alone.</summary>
    [Export] public float WordWidth { get; set; } = 130;
    [Export] public float LoneWordWidth { get; set; } = 230;
    [Export] public int SmallNameSize { get; set; } = 18;
    [Export] public float NameGap { get; set; } = 6;
    /// <summary>From the middle of the tray to the names while the die lies there.</summary>
    [Export] public float DieReach { get; set; } = 60;
    /// <summary>The parts of the closing in which the old words go and the line's own words come.</summary>
    [Export] public float FadeOutBy { get; set; } = 0.4f;
    [Export] public float FadeInFrom { get; set; } = 0.55f;

    /// <summary>The height of a capital, as a part of the font size.</summary>
    private const float Capital = 0.78f;

    private string _word = "", _number = "";
    private (string Text, int Size) _left, _right;
    private Color _tone;
    private int _wordSize;
    private float _wordX, _wordRest, _numberRest, _room, _wordAge, _numberAge;
    private bool _wordUp, _numberUp;

    private Font Bold => GetThemeFont("font", "CombatLogCaption");
    private Font Plain => GetThemeFont("normal_font", "CombatLogText");

    public override string RowText => _last == null ? "" : string.Join(" | ", new[]
    {
        _word, _last.Roll.Card.Label,
        _last.Damage is { } damage ? $"{damage.Amount} {(damage.Types.Length > 0 ? damage.Types : "damage")}" : "",
    }.Where(text => text.Length > 0));

    public override bool DamageShown => _numberUp && _number.Length > 0;

    protected override void FillRow(CombatRoll roll, RollDamage? damage)
    {
        bool same = _word == roll.OutcomeWord && _wordUp;
        (_word, _tone) = (roll.OutcomeWord, RollTone.ForRow(roll));
        _number = damage?.Amount.ToString() ?? "";
        _wordSize = Width(Bold, _word, WordSizes[0]) <= (damage == null ? LoneWordWidth : WordWidth) ? WordSizes[0] : WordSizes[1];
        _room = damage == null ? 0 : Mathf.Max(_dice.WidthOf(damage), Width(Bold, _number, WordSizes[0]));
        float word = Width(Bold, _word, _wordSize), all = damage == null ? word : word + WordGap + _room;
        _wordRest = (word - all) / 2;
        _numberRest = (all - _room) / 2;
        if (!same) _wordX = _wordRest;
        var sum = _modifiers.Of(roll);
        float half = Log.TextRect.Size.X / 2;
        _left = Fit(roll.Card.From, half - NameGap - Mathf.Max(Mathf.Max(all / 2, DieReach), _modifiers.Reach(sum, own: true)));
        _right = Fit(roll.Card.To, half - NameGap - Mathf.Max(Mathf.Max(all / 2, DieReach), _modifiers.Reach(sum, own: false)));
    }

    /// <summary>The name at its normal size, else smaller, else cut short.</summary>
    private (string, int) Fit(RollFighter? side, float width)
    {
        string name = side?.Name ?? "";
        if (Width(Plain, name, TextFontSize) <= width) return (name, TextFontSize);
        for (int length = name.Length; length > 0; length--)
        {
            string cut = length == name.Length ? name : name[..length].TrimEnd() + "...";
            if (Width(Plain, cut, SmallNameSize) <= width) return (cut, SmallNameSize);
        }
        return ("", SmallNameSize);
    }

    protected override void ShowSettledRow() => SetResultAlpha(1);

    protected override void SetResultAlpha(float alpha)
    {
        bool up = alpha >= 0.5f;
        if (up && !_wordUp) _wordAge = 0;
        _wordUp = up;
        SetDamageAlpha(_current is { DiceDone: false } ? 0 : alpha);
    }

    protected override void SetDamageAlpha(float alpha)
    {
        bool up = alpha >= 0.5f;
        if (up && !_numberUp) _numberAge = 0;
        _numberUp = up;
    }

    public override void _Draw()
    {
        if (_last == null || Log.TrayRow is not { } row) return;
        float shut = _closing, middle = Size.Y / 2;
        DrawRect(new Rect2(Vector2.Zero, Size), Fill with { A = Fill.A * (1 - shut) });
        if (!_alone) DrawRect(new Rect2(0, 0, Size.X, Log.RuleHeight), LineInk with { A = LineInk.A * (1 - shut) });

        var text = Log.TextRect;
        float start = text.Position.X - GlobalPosition.X, end = start + text.Size.X;
        var origin = _place.Position - GlobalPosition;
        var line = shut > 0 ? row.Rest : System.Array.Empty<TraySpan>();
        // A line that breaks has no one place for the words to go to.
        bool whole = line.Count > 0 && line.All(span => !span.Own || span.At.Y == 0);
        int word = whole && _wordUp ? At(line, span => span.Tip is { Rows: { Count: > 1 } rows } && rows[^1].Label == _word) : -1;
        int number = whole && _numberUp && _number.Length > 0 ? At(line, span => span.Bold && span.Text == _number) : -1;
        int from = whole && _left.Size == TextFontSize ? At(line, span => span.Text == _left.Text) : -1;
        // The name opens the sentence, after the action's name when the line has one.
        for (int i = 0; i < from; i++) if (line[i].Span.Ink != LogInk.Action) { from = -1; break; }

        float going = Mathf.Clamp(1 - shut / FadeOutBy, 0, 1), coming = Mathf.Clamp((shut - FadeInFrom) / (1 - FadeInFrom), 0, 1);
        var card = _last.Roll.Card;
        float nameY = Mathf.Lerp(middle + Capital * TextFontSize / 2, origin.Y + row.Ascent, from >= 0 ? Ease(shut) : 0);
        float nameX = from >= 0 ? Mathf.Lerp(start, origin.X + line[from].At.X, Ease(shut)) : start;
        Write(Plain, _left.Text, new Vector2(nameX, nameY), _left.Size, Ink(row, card.From) with { A = from >= 0 ? 1 : going });
        Write(Plain, _right.Text, new Vector2(end - Width(Plain, _right.Text, _right.Size), middle + Capital * TextFontSize / 2), _right.Size, Ink(row, card.To) with { A = going });
        if (_wordUp) Move(row, word < 0 ? null : line[word], origin, _word, _wordX, _wordSize, _wordAge < WordPopSeconds, _tone, going);
        if (_numberUp && _number.Length > 0)
            Move(row, number < 0 ? null : line[number], origin, _number, _numberRest, WordSizes[0], _numberAge < NumberPopSeconds, UiColors.Text, going);
        for (int i = 0; i < line.Count; i++)
            if (i != word && i != number && i != from)
                Write(row.FontOf(line[i].Span.Bold), line[i].Span.Text, origin + line[i].At + Vector2.Down * row.Ascent, row.TextSize, row.ColorOf(line[i].Span.Ink) with { A = coming });
    }

    /// <summary>A large word in the tray, on its way to <paramref name="to"/> as the tray closes, or fading with no place to go.</summary>
    private void Move(CombatLogEntryView row, TraySpan? to, Vector2 origin, string text, float x, int size, bool pop, Color color, float going)
    {
        var center = new Vector2(Size.X / 2 + x, Size.Y / 2);
        if (_closing > 0 && to is { } place)
        {
            int step = Mathf.Min((int)(_closing * WordSizes.Length), WordSizes.Length - 1);
            size = Mathf.Min(size, WordSizes[step]);
            float way = Ease(_closing);
            var font = Bold;
            if (step == WordSizes.Length - 1) (text, font) = (place.Span.Text, row.FontOf(place.Span.Bold));
            float middle = Mathf.Lerp(center.X, origin.X + place.At.X + place.Width / 2, way);
            float foot = Mathf.Lerp(center.Y + Capital * size / 2, origin.Y + place.At.Y + row.Ascent, way);
            Write(font, text, new Vector2(middle - Width(font, text, size) / 2, foot), size, color.Lerp(row.ColorOf(place.Span.Ink), way));
            return;
        }
        if (pop) size = PopSize;
        Write(Bold, text, new Vector2(center.X - Width(Bold, text, size) / 2, center.Y + Capital * size / 2), size, color with { A = _closing > 0 ? going : 1 });
    }

    private void Write(Font font, string text, Vector2 at, int size, Color color)
    {
        if (text.Length > 0 && color.A > 0) DrawString(font, at.Round(), text, HorizontalAlignment.Left, -1, size, color);
    }

    private static Color Ink(CombatLogEntryView row, RollFighter? side) => side is { Enemy: true } ? row.EnemyInk : row.AllyInk;

    private static int At(IReadOnlyList<TraySpan> line, System.Func<LogSpan, bool> fits)
    {
        for (int i = 0; i < line.Count; i++) if (line[i].Own && fits(line[i].Span)) return i;
        return -1;
    }

    private static float Width(Font font, string text, int size) => font.GetStringSize(text, HorizontalAlignment.Left, -1, size).X;
}
