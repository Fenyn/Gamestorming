using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>The words of the center roll: the result, the damage, and the name of the one who saves.</summary>
public partial class CenterRoll
{
    [ExportGroup("Words")]
    [Export] public int[] WordSizes { get; set; } = { 63, 54, 45 };
    [Export] public int PopSize { get; set; } = 72;
    [Export] public float WordPopSeconds { get; set; } = 0.06f;
    [Export] public float NumberPopSeconds { get; set; } = 0.05f;
    /// <summary>The gap between the result and the damage, and how fast the result makes room.</summary>
    [Export] public float WordGap { get; set; } = 20;
    [Export] public float WordSlide { get; set; } = 1600;
    /// <summary>From the middle of the die to the top of the name under it.</summary>
    [Export] public float NameDrop { get; set; } = 84;
    [Export] public Color Edge { get; set; } = new(0.05f, 0.06f, 0.07f);
    /// <summary>The part of a flight's time that a save takes.</summary>
    [Export] public float SaveFlight { get; set; } = 0.75f;

    /// <summary>The height of a capital, as a part of the font size.</summary>
    public const float Capital = 0.78f;

    private string _word = "", _number = "";
    private CombatRoll? _filled;
    private Color _tone;
    private int _wordSize;
    private float _wordX, _wordRest, _numberRest, _room, _wordAge, _numberAge;
    private bool _wordUp, _numberUp, _wordAway;

    private Font Bold => GetThemeFont("font", "CombatLogCaption");

    public override string RowText => _last == null ? "" : string.Join(" | ", new[]
    {
        _word, _last.Roll.Card.Label,
        _last.Damage is { } damage ? $"{damage.Amount} {(damage.Types.Length > 0 ? damage.Types : "damage")}" : "",
    }.Where(text => text.Length > 0));

    public override bool DamageShown => _numberUp && _number.Length > 0;

    protected override void FillRow(CombatRoll roll, RollDamage? damage)
    {
        bool same = ReferenceEquals(roll, _filled) && _wordUp;
        _filled = roll;
        // The word is in the log already when its damage comes late.
        _wordAway = _current is { Again: true } || same && !_owes && !Held;
        (_word, _tone) = (roll.OutcomeWord, RollTone.ForRow(roll));
        _number = damage?.Amount.ToString() ?? "";
        _room = damage == null ? 0 : Mathf.Max(_dice.WidthOf(damage), Width(Bold, _number, WordSizes[0]));
        float free = RollSize.X - (damage == null ? 0 : WordGap + _room);
        _wordSize = WordSizes.FirstOrDefault(size => Width(Bold, _word, size) <= free, WordSizes[^1]);
        float word = _wordAway ? 0 : Width(Bold, _word, _wordSize);
        float all = damage == null ? word : _wordAway ? _room : word + WordGap + _room;
        _wordRest = (word - all) / 2;
        _numberRest = (all - _room) / 2;
        if (!same) _wordX = _wordRest;
        _restAge = 0;
        if (Visible) PlaceDice();
    }

    protected override void BuildShort()
    {
        SetResultAlpha(0);
        _tween = NewTween();
        _tween.TweenInterval(ShortStepSeconds);
        _tween.TweenCallback(Callable.From(() => SetResultAlpha(1)));
        _tween.TweenInterval(ShortStepSeconds);
        _tween.TweenCallback(Callable.From(AfterResult));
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
        if (_last == null || _gone) return;
        if (_wordUp && !_wordAway) Large(_word, _wordX, _wordAge < WordPopSeconds ? PopSize : _wordSize, _tone);
        if (_numberUp) Large(_number, _numberRest, _numberAge < NumberPopSeconds ? PopSize : WordSizes[0], UiColors.Text);
        if (!OneOfMany || _last.Roll is not { IsSave: true, Card.To: { } saver }) return;
        var font = GetThemeFont("normal_font", "CombatLogText");
        var ink = _spot is { } spot && IsInstanceValid(spot.Row) ? saver.Enemy ? spot.Row.EnemyInk : spot.Row.AllyInk : UiColors.Text;
        RollChip.Text(this, font, saver.Name, new Vector2((Size.X - Width(font, saver.Name, TextFontSize)) / 2,
            Size.Y / 2 - _die.Lift + NameDrop + Capital * TextFontSize), TextFontSize, ink, Edge);
    }

    private void Large(string text, float x, int size, Color color)
        => RollChip.Text(this, Bold, text, new Vector2(Size.X / 2 + x - Width(Bold, text, size) / 2, Size.Y / 2 - _die.Lift + Capital * size / 2), size, color, Edge);

    private static float Width(Font font, string text, int size) => font.GetStringSize(text, HorizontalAlignment.Left, -1, size).X;
}
