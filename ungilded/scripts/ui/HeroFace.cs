using System;
using Godot;

namespace Ungilded.UI;

/// <summary>One hero in the corner strip.</summary>
public sealed record HeroFaceView(int Id, string Name, Texture2D? Portrait, int Hp, int MaxHp, bool Autobattle, bool Fallen);

/// <summary>A hero's face with an HP bar. A click hands the hero to the AI or takes the hero back;
/// the frame lights and the badge shows while the AI plays the hero.</summary>
public partial class HeroFace : Button
{
    /// <summary>Raised with the hero's id and the autobattle state the click asks for.</summary>
    public event Action<int, bool>? AutobattleToggled;

    [Export] public TextureRect Portrait { get; set; } = null!;
    [Export] public ProgressBar HpBar { get; set; } = null!;
    [Export] public Control Badge { get; set; } = null!;
    [Export] public float FallenOpacity { get; set; } = 0.4f;

    private int _id;

    public int HeroId => _id;

    public override void _Ready() => Toggled += on =>
    {
        Badge.Visible = on;
        AutobattleToggled?.Invoke(_id, on);
    };

    /// <summary>The controller presses a button where the mouse clicks.</summary>
    public override string _GetTooltip(Vector2 atPosition)
        => Devices.InputDevice.PadActive ? TooltipText.Replace("Click to", $"{InputNames.KeyLabelFor(InputNames.UiAccept)}  to") : TooltipText;

    public void Render(HeroFaceView hero, bool locked)
    {
        _id = hero.Id;
        Portrait.Texture = hero.Portrait;
        Portrait.Modulate = Colors.White with { A = hero.Fallen ? FallenOpacity : 1f };
        HpBar.MaxValue = Math.Max(1, hero.MaxHp);
        HpBar.Value = Math.Clamp(hero.Hp, 0, Math.Max(1, hero.MaxHp));
        SetPressedNoSignal(hero.Autobattle);
        Badge.Visible = hero.Autobattle;
        Disabled = locked;
        MouseDefaultCursorShape = locked ? CursorShape.Arrow : CursorShape.PointingHand;
        TooltipText = $"{hero.Name}\nHP {hero.Hp}/{hero.MaxHp}"
            + (locked ? "" : hero.Autobattle ? "\nClick to stop autobattle." : "\nClick to start autobattle.");
    }
}
