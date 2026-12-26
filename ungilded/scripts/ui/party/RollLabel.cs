using Godot;

namespace Ungilded.UI;

/// <summary>A label that counts from the number it shows to the next one. Words change at once.</summary>
public partial class RollLabel : Label
{
    private Tween? _rolling;
    private string _target = "";

    /// <summary>What the label shows, or is counting to.</summary>
    public string Target => _target;

    public void Set(string text, bool roll)
    {
        string was = _target;
        _target = text;
        _rolling?.Kill();
        if (!roll || !Split(was, out int from, out string oldTail) || !Split(text, out int to, out string tail) || oldTail != tail && !(oldTail.StartsWith('/') && tail.StartsWith('/')) || from == to)
        {
            Text = text;
            return;
        }
        bool signed = text[0] is '+' or '-';
        _rolling = CreateTween();
        _rolling.TweenMethod(Callable.From<int>(n => Text = (signed ? n.ToString("+0;-0;+0") : n.ToString()) + tail), from, to, MenuMotion.Seconds(this, "count"));
        _rolling.TweenCallback(Callable.From(() => Text = _target));
    }

    /// <summary>A whole number, and the words or "/19" after it. "1d8+4" is not a number.</summary>
    private static bool Split(string text, out int number, out string tail)
    {
        int end = 0;
        while (end < text.Length && (char.IsDigit(text[end]) || end == 0 && text[end] is '+' or '-')) end++;
        tail = text[end..];
        return int.TryParse(text[..end], out number) && (tail.Length == 0 || tail[0] is ' ' or '/');
    }
}
