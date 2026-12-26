using Godot;

namespace Ungilded.UI;

/// <summary>How the party menu's parts move. The times and distances are the "PartyMotion" constants of the
/// menu's theme, in milliseconds and pixels. Nothing waits for a move to end.</summary>
public static class MenuMotion
{
    private static readonly StringName Look = "PartyMotion", Running = "menu_move", Rest = "menu_rest";

    public static float Seconds(Control part, StringName name) => part.GetThemeConstant(name, Look) / 1000f;
    public static float Pixels(Control part, StringName name) => part.GetThemeConstant(name, Look);

    /// <summary>Bring a freely placed part in from the left of its place, after <paramref name="turn"/> others.</summary>
    public static void SlideIn(Control part, int turn = 0)
    {
        var tween = Restart(part);
        var rest = part.HasMeta(Rest) ? part.GetMeta(Rest).AsVector2() : part.Position;
        part.SetMeta(Rest, rest);
        part.Position = rest - new Vector2(Pixels(part, "slide_pixels"), 0);
        part.Modulate = Colors.Transparent;
        float wait = turn * Seconds(part, "stagger");
        tween.TweenProperty(part, "position", rest, Seconds(part, "slide")).SetDelay(wait);
        tween.TweenProperty(part, "modulate", Colors.White, Seconds(part, "slide")).SetDelay(wait);
    }

    public static void FadeIn(Control part)
    {
        part.Modulate = Colors.Transparent;
        Restart(part).TweenProperty(part, "modulate", Colors.White, Seconds(part, "slide"));
    }

    /// <summary>Show a part larger than it is, and let it settle.</summary>
    public static void Punch(Control part, string percent = "punch_percent")
    {
        part.PivotOffset = part.Size / 2;
        part.Scale = Vector2.One * Pixels(part, percent) / 100f;
        Restart(part).TweenProperty(part, "scale", Vector2.One, Seconds(part, "punch"));
    }

    public static void Fill(Range bar, double value, bool roll)
    {
        if (roll) Restart(bar).TweenProperty(bar, "value", value, Seconds(bar, "count"));
        else
        {
            Stop(bar);
            bar.Value = value;
        }
    }

    private static void Stop(Control part)
    {
        if (part.HasMeta(Running)) (part.GetMeta(Running).AsGodotObject() as Tween)?.Kill();
    }

    private static Tween Restart(Control part)
    {
        Stop(part);
        var tween = part.CreateTween().SetParallel().SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
        part.SetMeta(Running, tween);
        return tween;
    }
}
