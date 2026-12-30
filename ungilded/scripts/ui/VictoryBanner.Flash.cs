using System.Threading;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.UI;

/// <summary>The short form: the headline alone, with no figures and no Continue, its frame's top
/// <see cref="FlashFrameTop"/> pixels down so the heroes below stay in view. It fades in, holds
/// for <see cref="FlashHoldSeconds"/> and fades out. A click ends it early.</summary>
public partial class VictoryBanner
{
    private static readonly StringName MarginTop = "margin_top";

    [Export] public double FlashHoldSeconds { get; set; } = 1.0;
    /// <summary>The hold when a hero died.</summary>
    [Export] public double FlashDeadHoldSeconds { get; set; } = 2.0;
    [Export] public double FlashFadeSeconds { get; set; } = 0.3;

    /// <summary>Pixels from the banner's top to the short form's frame. The full form stays centred.</summary>
    [Export] public int FlashFrameTop { get; set; } = 200;

    private TaskCompletionSource? _flash;
    private int? _marginTop;

    /// <summary>True while the short form shows.</summary>
    public bool Flashing => _flash != null;

    /// <summary>Show <paramref name="text"/> and the <paramref name="dead"/> briefly. Ends when the banner is hidden again.</summary>
    public async Task Flash(string text, Color color, CancellationToken token, System.Collections.Generic.IReadOnlyList<FallenHero> dead)
    {
        HideResult();
        RenderRows(new CombatResultsView { Dead = dead });
        _resultLabel.Text = text.TrimEnd('!');
        _resultLabel.AddThemeColorOverride("font_color", color);
        _continueButton.Visible = false;
        GetNode<Control>("%Actions").Visible = false;
        GetNode<Control>("%Frame").Modulate = Colors.White;
        PlaceFrame(flash: true);
        Modulate = Colors.Transparent;
        Visible = true;
        HoldModal();
        var done = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        _flash = done;
        _reveal = CreateTween();
        _reveal.TweenProperty(this, "modulate:a", 1.0, RevealSeconds);
        _reveal.TweenInterval(dead.Count > 0 ? FlashDeadHoldSeconds : FlashHoldSeconds);
        _reveal.TweenProperty(this, "modulate:a", 0.0, FlashFadeSeconds);
        _reveal.TweenCallback(Callable.From(HideResult));
        try { await done.Task.WaitAsync(token); }
        finally { if (ReferenceEquals(_flash, done)) HideResult(); }
    }

    /// <summary>Undo the short form's changes and release its waiter.</summary>
    private void EndFlash()
    {
        Modulate = Colors.White;
        GetNode<Control>("%Actions").Visible = true;
        PlaceFrame(flash: false);
        var done = _flash;
        _flash = null;
        done?.TrySetResult();
    }

    /// <summary>The short form's frame hangs <see cref="FlashFrameTop"/> down; the full form's is centred.</summary>
    private void PlaceFrame(bool flash)
    {
        var margin = GetNode<MarginContainer>("%Margin");
        _marginTop ??= margin.GetThemeConstant(MarginTop);
        margin.AddThemeConstantOverride(MarginTop, flash ? FlashFrameTop : _marginTop.Value);
        GetNode<Control>("%Center").SizeFlagsVertical = flash ? SizeFlags.ShrinkBegin : SizeFlags.ExpandFill;
    }
}
