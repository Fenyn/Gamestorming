using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Autoload;
using Ungilded.Freeplay;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>What the homestead stores: the items on the left by kind, and on the right what the chosen one is worth. The game stands still while the page is open.</summary>
public partial class StoragePage : CanvasLayer
{
    [Export] public PackedScene SlotScene { get; set; } = null!;
    [Export] public PackedScene RowScene { get; set; } = null!;
    /// <summary>Pictures of the homestead's items, and of gear.</summary>
    [Export] public ItemIconCatalog Goods { get; set; } = null!;
    [Export] public ItemIconCatalog Gear { get; set; } = null!;
    /// <summary>The width of what can be done with an item, and of each of its buttons.</summary>
    [Export] public float ActNameWidth { get; set; }
    [Export] public float ActWidth { get; set; }
    [Export] public string PickCaption { get; set; } = "";
    [Export] public string TabCaption { get; set; } = "";
    [Export] public string BackCaption { get; set; } = "";
    [Export] public string CloseCaption { get; set; } = "";

    /// <summary>Something was sold, broken down, studied or thrown away.</summary>
    public event Action? Changed;

    private readonly Dictionary<string, ItemSlot> _slots = new();
    private readonly List<OfferRow> _rows = new();
    private Button[] _tabs = [];
    private IReadOnlyList<StoredView> _items = [];
    private StorageBook _book = null!;
    private Action? _closed, _arrange;
    private StorageTab _tab;
    private string? _picked;
    private int _place;
    private KeyHintBar _hints = null!;
    private Button _slotsButton = null!;

    public override void _Ready()
    {
        (_hints, _slotsButton) = (GetNode<KeyHintBar>("%Hints"), GetNode<Button>("%Arrange"));
        _tabs = GetNode("%Tabs").GetChildren().OfType<Button>().ToArray();
        for (int n = 0; n < _tabs.Length; n++) { var tab = (StorageTab)n; _tabs[n].Pressed += () => ShowTab(tab); }
        _hints.Clicked += OnAction;
        _slotsButton.Pressed += () => Callable.From(() => { var arrange = _arrange; Close(); arrange?.Invoke(); }).CallDeferred();
        GetViewport().GuiFocusChanged += OnFocus;
        Hide();
    }

    /// <param name="arrange">Opens the slots of the chest the party stands at, or null.</param>
    public void Open(HomesteadState state, Func<string, string> name, Action? closed = null, Action? arrange = null)
    {
        if (Visible) return;
        _book = new(state, new HomesteadOffers(state, Goods, Gear, name), name, state.TabOf);
        (_closed, _arrange, _tab, _picked, _place) = (closed, arrange, StorageTab.All, null, 0);
        _slotsButton.Visible = arrange != null;
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        Show();
        Render();
        FocusPicked();
    }

    public void Close()
    {
        if (!Visible) return;
        Shut();
        _closed?.Invoke();
    }

    private void Shut()
    {
        Hide();
        Empty();
        GetTree().Paused = false;
        ModalStack.Instance?.Pop(this);
    }

    public override void _ExitTree()
    {
        GetViewport().GuiFocusChanged -= OnFocus;
        if (Visible) Shut();
    }

    public override void _Input(InputEvent e)
    {
        if (!Visible || e.IsEcho()) return;
        if (e.IsActionPressed(InputNames.UiCancel)) OnAction(InputNames.UiCancel);
        else if (e.IsActionPressed(InputNames.MenuPrev)) OnAction(InputNames.MenuPrev);
        else if (e.IsActionPressed(InputNames.MenuNext)) OnAction(InputNames.MenuNext);
        else if (OnItem && e.IsActionPressed(InputNames.UiAccept)) OnAction(InputNames.UiAccept);
        else return;
        GetViewport().SetInputAsHandled();
    }

    private bool OnItem => GetViewport().GuiGetFocusOwner() is ItemSlot;
    private bool OnAct => GetViewport().GuiGetFocusOwner() is Button button && _rows.Any(row => row.Acts.Contains(button));

    private void OnAction(StringName action)
    {
        if (action == InputNames.MenuPrev) Turn(-1);
        else if (action == InputNames.MenuNext) Turn(1);
        else if (action == InputNames.UiCancel) { if (OnAct) FocusPicked(); else Close(); }
        else if (OnItem) FocusAct(0, 0);
        else if (GetViewport().GuiGetFocusOwner() is Button { Disabled: false } button) button.EmitSignal(BaseButton.SignalName.Pressed);
    }

    private void Turn(int step)
    {
        int next = (int)_tab;
        do next = (next + step + _tabs.Length) % _tabs.Length; while (_tabs[next].Disabled);
        ShowTab((StorageTab)next);
    }

    private void ShowTab(StorageTab tab)
    {
        (_tab, _picked, _place) = (tab, null, 0);
        Render();
        FocusPicked();
    }

    private void Render()
    {
        Empty();
        var all = _book.Read();
        for (int n = 0; n < _tabs.Length; n++)
        {
            var tab = (StorageTab)n;
            _tabs[n].Disabled = tab != StorageTab.All && all.All(item => item.Tab != tab);
        }
        if (_tabs[(int)_tab].Disabled) _tab = StorageTab.All;
        for (int n = 0; n < _tabs.Length; n++) _tabs[n].SetPressedNoSignal(n == (int)_tab);
        _items = _tab == StorageTab.All ? all : all.Where(item => item.Tab == _tab).ToList();
        foreach (var item in _items)
        {
            var slot = SlotScene.Instantiate<ItemSlot>();
            GetNode<Control>("%Items").AddChild(slot);
            slot.Show(item.Slot);
            slot.FocusMode = Control.FocusModeEnum.All;
            slot.Pressed += slot.GrabFocus;
            UiFocus.FollowMouse(slot);
            slot.FocusEntered += () => Pick(item.Item);
            _slots[item.Item] = slot;
        }
        GetNode<Label>("%Load").Text = _book.Load;
        GetNode<LoadBar>("%Bar").Present(_book.Share, _book.Over);
        // The next item takes the place of one that is gone.
        if (_items.All(item => item.Item != _picked)) _picked = _items.Count == 0 ? null : _items[Math.Min(_place, _items.Count - 1)].Item;
        ShowPicked();
    }

    /// <summary>Put the focus on an item of the page that is open.</summary>
    public void Choose(string item) => UiFocus.Grab(_slots.GetValueOrDefault(item));

    private void Pick(string item)
    {
        if (item == _picked) return;
        _picked = item;
        ShowPicked();
    }

    private void ShowPicked()
    {
        ClearRows();
        foreach (var (id, slot) in _slots) slot.Lit = id == _picked;
        var shown = _items.FirstOrDefault(item => item.Item == _picked);
        GetNode<Control>("%Details").Visible = shown != null;
        if (shown == null) return;
        _place = _items.ToList().IndexOf(shown);
        GetNode<TextureRect>("%ItemIcon").Texture = shown.Slot.Icon;
        GetNode<Label>("%ItemName").Text = shown.Name;
        GetNode<Label>("%ItemBulk").Text = shown.Bulk;
        GetNode<Label>("%ItemCount").Text = $"{shown.Slot.Count}";
        GetNode<Label>("%ItemGain").Text = shown.Gain;
        foreach (var act in _book.ActsFor(shown.Item))
        {
            var row = RowScene.Instantiate<OfferRow>();
            GetNode<Control>("%Acts").AddChild(row);
            row.Show(act);
            row.Align(ActNameWidth, ActWidth);
            row.Done += () => Taken(row);
            _rows.Add(row);
        }
    }

    private void Taken(OfferRow row)
    {
        int at = _rows.IndexOf(row), act = Math.Max(0, row.Acts.ToList().FindIndex(button => button.HasFocus()));
        string? item = _picked;
        Changed?.Invoke();
        // The pressed button is still at work in this call.
        Callable.From(() =>
        {
            if (!Visible) return;
            Render();
            if (_picked == item) FocusAct(at, act); else FocusPicked();
        }).CallDeferred();
    }

    private void FocusPicked()
    {
        if (_picked != null) UiFocus.Grab(_slots[_picked]);
        else RenderHints();
    }

    /// <summary>The button there, or the nearest that works. The item keeps the focus when none does.</summary>
    private void FocusAct(int row, int act)
    {
        var next = _rows.SelectMany((r, i) => r.Acts.Select((b, n) => (Button: b, Row: i, Act: n))).Where(b => !b.Button.Disabled)
            .OrderBy(b => (Math.Abs(b.Row - row), Math.Abs(b.Act - act))).FirstOrDefault().Button;
        if (next != null) UiFocus.Grab(next); else FocusPicked();
    }

    private void OnFocus(Control _) { if (Visible) RenderHints(); }

    private void RenderHints()
    {
        var hints = new List<(StringName, string)> { (InputNames.MenuPrev, ""), (InputNames.MenuNext, TabCaption) };
        if (OnItem ? _rows.Any(row => row.Acts.Any(act => !act.Disabled)) : GetViewport().GuiGetFocusOwner() is Button { Disabled: false }) hints.Add((InputNames.UiAccept, PickCaption));
        hints.Add((InputNames.UiCancel, OnAct ? BackCaption : CloseCaption));
        _hints.Show(hints);
    }

    private void ClearRows()
    {
        foreach (var row in _rows) { row.GetParent().RemoveChild(row); row.QueueFree(); }
        _rows.Clear();
    }

    private void Empty()
    {
        ClearRows();
        foreach (var slot in _slots.Values) { slot.GetParent().RemoveChild(slot); slot.QueueFree(); }
        _slots.Clear();
    }
}
