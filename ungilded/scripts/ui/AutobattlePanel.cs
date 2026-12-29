using System;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// The Stop Autobattle button above the hero card while the AI plays a hero's turn, in the place the
/// action row takes while the player aims. Its key is the menu row's key. After a press it stays
/// greyed until the AI's current action ends and the command menu opens.
/// </summary>
public partial class AutobattlePanel : PanelContainer
{
    public event Action? StopPressed;

    /// <summary>The hero card the panel sits above.</summary>
    [Export] public Control DockCard { get; set; } = null!;

    /// <summary>Pixels between the card and the panel.</summary>
    [Export] public float Gap { get; set; } = 8f;

    [Export] public float RowHeight { get; set; } = 34f;

    private CaptionButton _stop = null!;
    private HudRoot? _hud;

    public Button StopButton => _stop;

    public override void _Ready()
    {
        _stop = GetNode<CaptionButton>("%StopButton");
        _stop.SetMinHeight(RowHeight);
        _stop.Pressed += Stop;
        Settings.KeyBindings.Watch(this, () => _stop.SetKeyText(InputNames.KeyLabelFor(StopAction)));
        _hud = HudRoot.Find(this);
        Visible = false;
        MinimumSizeChanged += Redock;
        VisibilityChanged += Redock;
        DockCard.Resized += Redock;
        DockCard.VisibilityChanged += Redock;
    }

    public void Render(bool shown, bool canStop)
    {
        _stop.SetEnabled(canStop);
        Visible = shown;
    }

    public override void _UnhandledInput(InputEvent @event)
    {
        if (!IsVisibleInTree() || _stop.Disabled || !@event.IsActionPressed(StopAction)) return;
        Stop();
        GetViewport().SetInputAsHandled();
    }

    /// <summary>The menu row has no button on the controller, so the panel borrows the one that switches
    /// creatures while a hero aims.</summary>
    private static StringName StopAction => Devices.InputDevice.PadActive ? InputNames.SwitchCreature : InputNames.Autobattle;

    private void Stop()
    {
        if (_hud?.ModalActive != true) StopPressed?.Invoke();
    }

    /// <summary>Deferred, so it reads the card after the card's own layout pass.</summary>
    private void Redock() => Callable.From(Place).CallDeferred();

    private void Place()
    {
        if (!IsInsideTree() || !DockCard.IsVisibleInTree()) return;
        Size = GetCombinedMinimumSize();
        GlobalPosition = CardDock.Above(DockCard, Size, Gap);
    }
}
