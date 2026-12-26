using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>An option with a list of choices, stepped with the arrows at its value or with left and
/// right. Enter takes the next choice and wraps. The mouse
/// works the arrows alone: they pass their press up to the row, so a row that took clicks too would
/// step twice.</summary>
public partial class OptionRow : SettingRow
{
    /// <summary>Fires with the choice's index when the player picks one.</summary>
    public event Action<int>? Picked;

    [Export] public string[] Choices { get; set; } = Array.Empty<string>();

    /// <summary>Wait after the last step before <see cref="Picked"/> fires, for a choice that moves
    /// the window out from under the pointer. Zero fires at once.</summary>
    [Export] public float SettleSeconds { get; set; }

    private BaseButton _previous = null!, _next = null!;
    private Timer _settle = null!;
    private int _index;

    public override void _Ready()
    {
        base._Ready();
        _previous = GetNode<BaseButton>("%Previous");
        _next = GetNode<BaseButton>("%Next");
        _settle = GetNode<Timer>("%Settle");
        _previous.Pressed += () => Step(-1);
        _next.Pressed += () => Step(1);
        _settle.Timeout += () => Picked?.Invoke(_index);
        Show(0);
    }

    public void SetChoices(IEnumerable<string> choices) => Choices = choices.ToArray();

    /// <summary>Show a choice without firing <see cref="Picked"/>. A pick still settling stands.</summary>
    public void Show(int index)
    {
        if (_settle.IsStopped()) Display(index);
    }

    /// <summary>Drop a pick still settling.</summary>
    public void CancelPick() => _settle.Stop();

    private void Display(int index)
    {
        _index = index;
        ValueLabel.Text = index >= 0 && index < Choices.Length ? Choices[index] : "";
        _previous.Disabled = index <= 0;
        _next.Disabled = index >= Choices.Length - 1;
    }

    public void Step(int by) => Pick(Mathf.Clamp(_index + by, 0, Choices.Length - 1));

    public void Pick(int index)
    {
        if (index == _index) return;
        Display(index);
        Audio.SoundBoard.Instance?.Play("ui_step");
        if (SettleSeconds > 0f) _settle.Start(SettleSeconds);
        else Picked?.Invoke(index);
    }

    public override void _GuiInput(InputEvent e)
    {
        if (e.IsActionPressed(InputNames.UiLeft, true)) Step(-1);
        else if (e.IsActionPressed(InputNames.UiRight, true)) Step(1);
        else if (e.IsActionPressed(InputNames.UiAccept)) Pick((_index + 1) % Choices.Length);
        else return;
        AcceptEvent();
    }
}
