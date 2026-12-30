using System;
using Godot;

namespace Ungilded.UI;

/// <summary>One hero in the corner strip.</summary>
public sealed record HeroFaceView(int Id, string Name, Texture2D? Portrait, int Hp, int MaxHp, bool Autobattle, bool Fallen, int Dying)
{
    public HeroFate Fate => Fallen ? HeroFate.Dead : Hp <= 0 ? HeroFate.Down : HeroFate.Well;
}

/// <summary>A hero's face with an HP bar. A click hands the hero to the AI or takes the hero back;
/// the frame lights and the badge shows while the AI plays the hero.</summary>
public partial class HeroFace : Button
{
    /// <summary>Raised with the hero's id and the autobattle state the click asks for.</summary>
    public event Action<int, bool>? AutobattleToggled;

    [Export] public TextureRect Portrait { get; set; } = null!;
    [Export] public ProgressBar HpBar { get; set; } = null!;
    [Export] public Control Badge { get; set; } = null!;
    [Export] public FateMark Mark { get; set; } = null!;
    [Export] public Control MarkStrip { get; set; } = null!;
    [Export] public StyleBox DeadFrame { get; set; } = null!;
    [Export] public StyleBox DownFrame { get; set; } = null!;

    private static readonly StringName[] Frames = { "normal", "hover", "pressed", "hover_pressed", "disabled" };
    private readonly System.Collections.Generic.Dictionary<StringName, StyleBox> _frames = new();

    private int _id;

    public int HeroId => _id;

    public override void _Ready()
    {
        foreach (var name in Frames) _frames[name] = GetThemeStylebox(name);
        Toggled += on =>
        {
            Badge.Visible = on;
            AutobattleToggled?.Invoke(_id, on);
        };
    }

    /// <summary>The controller presses a button where the mouse clicks.</summary>
    public override string _GetTooltip(Vector2 atPosition)
        => Devices.InputDevice.PadActive ? TooltipText.Replace("Click to", $"{InputNames.KeyLabelFor(InputNames.UiAccept)}  to") : TooltipText;

    public void Render(HeroFaceView hero, bool locked)
    {
        _id = hero.Id;
        Portrait.Texture = hero.Portrait;
        var fate = hero.Fate;
        Mark.Present(fate, fate == HeroFate.Down && hero.Dying > 0 ? $"{hero.Dying}" : null);
        Mark.Shade(Portrait, fate);
        MarkStrip.Visible = fate != HeroFate.Well;
        HpBar.Visible = fate == HeroFate.Well;
        foreach (var (name, frame) in _frames)
            AddThemeStyleboxOverride(name, fate == HeroFate.Dead ? DeadFrame : fate == HeroFate.Down && !hero.Autobattle ? DownFrame : frame);
        HpBar.MaxValue = Math.Max(1, hero.MaxHp);
        HpBar.Value = Math.Clamp(hero.Hp, 0, Math.Max(1, hero.MaxHp));
        SetPressedNoSignal(hero.Autobattle);
        Badge.Visible = hero.Autobattle && !hero.Fallen;
        Disabled = locked = locked || hero.Fallen;
        MouseDefaultCursorShape = locked ? CursorShape.Arrow : CursorShape.PointingHand;
        TooltipText = $"{hero.Name}\n{(hero.Fallen ? "Dead" : $"HP {hero.Hp}/{hero.MaxHp}{(hero.Dying > 0 ? $"\nDying {hero.Dying}" : "")}")}"
            + (locked ? "" : hero.Autobattle ? "\nClick to stop autobattle." : "\nClick to start autobattle.");
    }
}
