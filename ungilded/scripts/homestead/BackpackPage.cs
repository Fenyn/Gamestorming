using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Autoload;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>The backpack on the menu key. The first row is the toolbar. An item goes to another slot by a drag, or by a press on it
/// and one on the slot; the two change places. At a chest its slots are there too. The game stands still while the page is open.</summary>
public partial class BackpackPage : CanvasLayer
{
    [Export] public PackedScene SlotScene { get; set; } = null!;
    [Export] public string MoveCaption { get; set; } = "";
    [Export] public string EatCaption { get; set; } = "";
    [Export] public string CloseCaption { get; set; } = "";

    /// <summary>Where the moving item stands from the lit slot when the mouse is not used, in pixels.</summary>
    [Export] public Vector2 LiftedBy { get; set; } = new(10, -18);

    /// <summary>An item changed its slot or was eaten.</summary>
    public event Action? Changed;

    /// <summary>Eats one of an item. False when nobody can now.</summary>
    public Func<string, bool> Eat { get; set; } = _ => false;

    /// <summary>Whether the menu key may open the page now.</summary>
    public Func<bool> CanOpen { get; set; } = () => true;

    private readonly List<ItemSlot> _slots = new();
    private Backpack _pack = null!;
    private string?[]? _chest;
    private PackView _view = null!;
    private TextureRect _lifted = null!;
    private Label _name = null!, _gain = null!;
    private Button _gameMenu = null!;
    private KeyHintBar _hints = null!;
    private int? _from;
    private int _lit;
    private bool _byMouse;

    public override void _Ready()
    {
        _lifted = GetNode<TextureRect>("%Lifted");
        _name = GetNode<Label>("%ItemName");
        _gain = GetNode<Label>("%Gain");
        _hints = GetNode<KeyHintBar>("%Hints");
        _hints.Clicked += key =>
        {
            if (key == InputNames.UiCancel) Close();
            else if (key == InputNames.FarmTurn) EatLit();
            else { _slots[_lit].GrabFocus(); Press(_lit); }
        };
        _gameMenu = GetNode<Button>("%GameMenu");
        UiFocus.FollowMouse(_gameMenu);
        _gameMenu.FocusEntered += Refresh;
        _gameMenu.FocusExited += Refresh;
        _gameMenu.Pressed += () =>
        {
            Close();
            PauseMenu.Instance?.Open();
        };
        Hide();
    }

    public void Set(Backpack pack, PackView view)
    {
        (_pack, _view) = (pack, view);
        for (int i = 0; i < pack.Slots.Count; i++) AddSlot(i < Backpack.RowSlots ? "%TopRow" : "%OtherRows");
    }

    private void AddSlot(string row)
    {
        int index = _slots.Count;
        var slot = SlotScene.Instantiate<ItemSlot>();
        slot.FocusMode = Control.FocusModeEnum.All;
        GetNode<Control>(row).AddChild(slot);
        slot.Pressed += () => Press(index);
        slot.MouseEntered += slot.GrabFocus;
        slot.FocusEntered += () => Light(index);
        _slots.Add(slot);
    }

    /// <summary>The slots after the backpack's are the chest's.</summary>
    private string? ItemAt(int index) => index < _pack.Slots.Count ? _pack.Slots[index] : _chest?[index - _pack.Slots.Count];

    private void SetItem(int index, string? item)
    {
        if (index < _pack.Slots.Count) _pack.Set(index, item);
        else _chest![index - _pack.Slots.Count] = item;
    }

    /// <param name="chest">The slots of the chest the party stands at, or null for the backpack alone.</param>
    public void Open(string?[]? chest = null)
    {
        if (Visible) return;
        _chest = chest;
        while (_slots.Count > _pack.Slots.Count)
        {
            _slots[^1].Free();
            _slots.RemoveAt(_slots.Count - 1);
        }
        for (int i = 0; i < (chest?.Length ?? 0); i++) AddSlot("%ChestRow");
        GetNode<Control>("%ChestPart").Visible = chest != null;
        _gameMenu.Visible = chest == null;
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        Show();
        Refresh();
        UiFocus.Grab(_slots[_pack.Row * Backpack.RowSlots + _pack.Place]);
    }

    public void Close()
    {
        if (!Visible) return;
        (_from, _lit) = (null, 0);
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
        else if (!_gameMenu.HasFocus() && (e.IsActionPressed(InputNames.UiAccept) || e.IsActionPressed(InputNames.FarmPackMove) || e.IsActionPressed(InputNames.Interact))) Press(_lit);
        else if (e.IsActionPressed(InputNames.FarmTurn)) EatLit();
        else return;
        GetViewport().SetInputAsHandled();
    }

    public override void _UnhandledInput(InputEvent e)
    {
        if (Visible || !IsMenuKey(e) || e is InputEventJoypadButton && !e.IsActionPressed(InputNames.FarmPack) || GetTree().Paused || ModalStack.Instance?.IsOpen == true || !CanOpen()) return;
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
                string? moved = ItemAt(from);
                SetItem(from, ItemAt(index));
                SetItem(index, moved);
                Changed?.Invoke();
            }
        }
        else if (ItemAt(index) != null) _from = index;
        Refresh();
    }

    /// <summary>The lit item can be eaten now. An item that moves has to be put down first.</summary>
    private bool LitIsFood => _from == null && !_gameMenu.HasFocus() && _view.CanEat(ItemAt(_lit));

    private void EatLit()
    {
        if (!LitIsFood || !Eat(ItemAt(_lit)!)) return;
        Changed?.Invoke();
        Refresh();
    }

    private void Light(int index)
    {
        _lit = index;
        Refresh();
    }

    private void Refresh()
    {
        if (_view == null!) return;
        bool onMenu = _gameMenu.HasFocus();
        for (int i = 0; i < _slots.Count; i++)
        {
            _slots[i].Show(_view.Of(ItemAt(i)));
            _slots[i].Lit = i == _lit && !onMenu;
            // The item under the moving one fades too, so the moving one stands out.
            _slots[i].Lifted = i == _from || _from != null && i == _lit;
        }
        string? shown = onMenu && _from == null ? null : ItemAt(_from ?? _lit);
        (_name.Text, _gain.Text) = (_view.NameOf(shown), _view.GainOf(shown));
        var hints = new List<(StringName, string)> { (InputNames.Interact, MoveCaption), (InputNames.UiCancel, CloseCaption) };
        if (LitIsFood) hints.Insert(1, (InputNames.FarmTurn, EatCaption));
        _hints.Show(hints);
        _lifted.Visible = _from != null;
        _lifted.Texture = _view.Of(shown).Icon;
    }
}
