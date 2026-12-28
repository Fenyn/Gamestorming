using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Autoload;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The backpack on the menu key. The first row is the toolbar. An item goes to another slot by a drag, or by a press on it
/// and one on the slot; the two change places. The game stands still while the page is open.</summary>
public partial class BackpackPage : CanvasLayer
{
    [Export] public PackedScene SlotScene { get; set; } = null!;
    [Export] public string MoveCaption { get; set; } = "";
    [Export] public string CloseCaption { get; set; } = "";

    /// <summary>Where the moving item stands from the lit slot when the mouse is not used, in pixels.</summary>
    [Export] public Vector2 LiftedBy { get; set; } = new(14, -14);

    /// <summary>An item changed its slot.</summary>
    public event Action? Changed;

    /// <summary>Whether the menu key may open the page now.</summary>
    public Func<bool> CanOpen { get; set; } = () => true;

    private readonly List<ItemSlot> _slots = new();
    private Backpack _pack = null!;
    private PackView _view = null!;
    private TextureRect _lifted = null!;
    private Label _name = null!;
    private KeyHintBar _hints = null!;
    private int? _from;
    private int _lit;
    private bool _byMouse;

    public override void _Ready()
    {
        _lifted = GetNode<TextureRect>("%Lifted");
        _name = GetNode<Label>("%ItemName");
        _hints = GetNode<KeyHintBar>("%Hints");
        _hints.Clicked += key => { if (key == InputNames.UiCancel) Close(); else Press(_lit); };
        GetNode<Button>("%GameMenu").Pressed += () =>
        {
            Close();
            PauseMenu.Instance?.Open();
        };
        Hide();
    }

    public void Set(Backpack pack, PackView view)
    {
        (_pack, _view) = (pack, view);
        for (int i = 0; i < pack.Slots.Count; i++)
        {
            int index = i;
            var slot = SlotScene.Instantiate<ItemSlot>();
            slot.FocusMode = Control.FocusModeEnum.All;
            GetNode<Control>(i < Backpack.RowSlots ? "%TopRow" : "%OtherRows").AddChild(slot);
            slot.Pressed += () => Press(index);
            slot.MouseEntered += slot.GrabFocus;
            slot.FocusEntered += () => Light(index);
            _slots.Add(slot);
        }
    }

    public void Open()
    {
        if (Visible) return;
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        Show();
        _hints.Show(new (StringName, string)[] { (InputNames.Interact, MoveCaption), (InputNames.UiCancel, CloseCaption) });
        Refresh();
        UiFocus.Grab(_slots[_pack.Row * Backpack.RowSlots + _pack.Place]);
    }

    public void Close()
    {
        if (!Visible) return;
        _from = null;
        Hide();
        GetTree().Paused = false;
        ModalStack.Instance?.Pop(this);
    }

    public override void _ExitTree() => Close();

    public override void _Input(InputEvent e)
    {
        if (!Visible) return;
        if (e is InputEventMouse) _byMouse = true;
        else if (e.IsPressed()) _byMouse = false;
        if (e is InputEventMouseButton { ButtonIndex: MouseButton.Left, Pressed: false } && _from is { } from)
        {
            int over = _slots.FindIndex(slot => slot.GetGlobalRect().HasPoint(slot.GetGlobalMousePosition()));
            if (over >= 0 && over != from) Press(over);
        }
        else if (IsMenuKey(e))
        {
            if (_from == null) Close();
            else { _from = null; Refresh(); }
        }
        else if (!GetNode<Button>("%GameMenu").HasFocus() && (e.IsActionPressed(InputNames.UiAccept) || e.IsActionPressed(InputNames.FarmPackMove) || e.IsActionPressed(InputNames.Interact))) Press(_lit);
        else return;
        GetViewport().SetInputAsHandled();
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (Visible || !IsMenuKey(e) || GetTree().Paused || ModalStack.Instance?.IsOpen == true || !CanOpen()) return;
        Open();
        GetViewport().SetInputAsHandled();
    }

    private static bool IsMenuKey(InputEvent e) => e.IsActionPressed(InputNames.UiCancel) || e.IsActionPressed(InputNames.FarmPack);

    public override void _Process(double delta)
    {
        if (!Visible || !_lifted.Visible) return;
        _lifted.GlobalPosition = _byMouse ? _lifted.GetGlobalMousePosition() - _lifted.Size / 2 : _slots[_lit].GlobalPosition + LiftedBy;
    }

    /// <summary>Lift the item of the slot, or put the lifted one there.</summary>
    private void Press(int index)
    {
        if (_from is { } from)
        {
            _from = null;
            if (from != index)
            {
                _pack.Swap(from, index);
                Changed?.Invoke();
            }
        }
        else if (_pack.Slots[index] != null) _from = index;
        Refresh();
    }

    private void Light(int index)
    {
        _lit = index;
        Refresh();
    }

    private void Refresh()
    {
        for (int i = 0; i < _slots.Count; i++)
        {
            _slots[i].Show(_view.Of(_pack.Slots[i]));
            _slots[i].Lit = i == _lit;
            _slots[i].Lifted = i == _from;
        }
        string? shown = _pack.Slots[_from ?? _lit];
        _name.Text = _view.NameOf(shown);
        _lifted.Visible = _from != null;
        _lifted.Texture = _view.Of(shown).Icon;
    }
}
