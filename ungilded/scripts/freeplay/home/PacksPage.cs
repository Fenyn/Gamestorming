using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Homestead;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>Who carries what on a trip from home: the new finds on the left, the heroes with their packs on the right. An item is lifted by a
/// press and goes to the hero pressed next. The game stands still while the page is open.</summary>
public partial class PacksPage : CanvasLayer
{
    [Export] public PackedScene SlotScene { get; set; } = null!;
    [Export] public PackedScene BannerScene { get; set; } = null!;
    /// <summary>Pictures of the homestead's items, and of gear.</summary>
    [Export] public ItemIconCatalog Goods { get; set; } = null!;
    [Export] public ItemIconCatalog Gear { get; set; } = null!;
    [Export] public string LiftCaption { get; set; } = "";
    [Export] public string LiftOneCaption { get; set; } = "";
    [Export] public string GiveCaption { get; set; } = "";
    [Export] public string EquipCaption { get; set; } = "";
    [Export] public string BackCaption { get; set; } = "";
    [Export] public string CloseCaption { get; set; } = "";
    [Export] public string LeaveCaption { get; set; } = "";
    /// <summary>Where the lifted item stands from the lit control when the mouse is not used, in pixels.</summary>
    [Export] public Vector2 LiftedBy { get; set; } = new(18, 18);

    /// <summary>Loot changed hands or stayed behind.</summary>
    public event Action? Changed;
    public event Action? Closed;

    /// <param name="Hero">Whose pack it is in, or null for a find.</param>
    private sealed record Holding(string? Hero, string Item, int Count);

    private readonly List<PackBanner> _banners = new();
    private readonly List<ItemSlot> _finds = new();
    private readonly Dictionary<ItemSlot, Holding> _things = new();
    private FreeplaySession _session = null!;
    private Holding? _lit, _lifted;
    private Button _takeAll = null!, _leave = null!;
    private TextureRect _hand = null!;
    private KeyHintBar _hints = null!;
    private bool _byMouse;

    public override void _Ready()
    {
        (_takeAll, _leave) = (GetNode<Button>("%TakeAll"), GetNode<Button>("%Leave"));
        (_hand, _hints) = (GetNode<TextureRect>("%Lifted"), GetNode<KeyHintBar>("%Hints"));
        _takeAll.Pressed += () => Do(_session.TakeAll);
        _leave.Pressed += () => { if (_lifted is { } held) Do(() => _session.LeaveLoot(held.Hero, held.Item, held.Count)); };
        foreach (var button in new[] { _takeAll, _leave }) button.MouseEntered += button.GrabFocus;
        _hints.Clicked += action =>
        {
            if (action == InputNames.UiCancel) StepBack();
            else if (action == InputNames.MenuGive) Lift(one: true);
            else if (action == InputNames.SetupConfirm) Equip();
            else if (GetViewport().GuiGetFocusOwner() is PackBanner banner) Give(banner);
            else Lift(one: false);
        };
        Devices.InputDevice.Watch(this, () => { if (Visible) RenderHints(); });
        Hide();
    }

    public void Open(FreeplaySession session)
    {
        if (Visible) return;
        (_session, _lit, _lifted) = (session, null, null);
        foreach (var hero in session.Heroes)
        {
            var banner = BannerScene.Instantiate<PackBanner>();
            GetNode<Control>("%Banners").AddChild(banner);
            banner.Pressed += () => Give(banner);
            _banners.Add(banner);
        }
        ModalStack.Instance?.Push(this);
        GetTree().Paused = true;
        Show();
        Render();
    }

    /// <summary>Shut the page. Finds nobody took stay behind.</summary>
    public void Close()
    {
        if (!Visible) return;
        Shut();
        _session.LeaveFinds();
        Changed?.Invoke();
        Closed?.Invoke();
    }

    private void Shut()
    {
        Hide();
        foreach (var banner in _banners) banner.QueueFree();
        foreach (var slot in _finds) slot.QueueFree();
        _banners.Clear();
        _finds.Clear();
        _things.Clear();
        GetTree().Paused = false;
        ModalStack.Instance?.Pop(this);
    }

    public override void _ExitTree() { if (Visible) Shut(); }

    public override void _Input(InputEvent e)
    {
        if (!Visible) return;
        if (e is InputEventMouse) _byMouse = true;
        else if (e.IsPressed()) _byMouse = false;
        if (e.IsEcho()) return;
        bool onItem = GetViewport().GuiGetFocusOwner() is ItemSlot;
        if (e.IsActionPressed(InputNames.UiCancel)) StepBack();
        else if (onItem && e.IsActionPressed(InputNames.UiAccept)) Lift(one: false);
        else if (onItem && e.IsActionPressed(InputNames.MenuGive)) Lift(one: true);
        else if (onItem && e.IsActionPressed(InputNames.SetupConfirm)) Equip();
        else return;
        GetViewport().SetInputAsHandled();
    }

    public override void _Process(double delta)
    {
        if (!Visible || !_hand.Visible) return;
        if (_byMouse) _hand.GlobalPosition = _hand.GetGlobalMousePosition() - _hand.Size / 2;
        else if (GetViewport().GuiGetFocusOwner() is { } at) _hand.GlobalPosition = at.GlobalPosition + LiftedBy;
    }

    private void StepBack()
    {
        if (_lifted == null) { Close(); return; }
        _lifted = null;
        Later();
    }

    private void Lift(bool one)
    {
        if (_lit is not { } lit || _lifted != null) return;
        _lifted = one ? lit with { Count = 1 } : lit;
        Later();
    }

    private void Give(PackBanner banner)
    {
        if (_lifted is { } held) Do(() => _session.GiveLoot(held.Hero, banner.HeroId, held.Item, held.Count));
    }

    private string? WhyNot => _lifted == null && _lit is { Hero: { } hero } lit ? _session.CantEquip(hero, lit.Item) : null;

    private void Equip()
    {
        if (WhyNot == "") Do(() => _session.Equip(_lit!.Hero!, _lit.Item));
    }

    private void Do(Action change)
    {
        change();
        _lifted = null;
        Changed?.Invoke();
        Later();
    }

    /// <summary>The pressed control is still at work in this call.</summary>
    private void Later() => Callable.From(() => { if (Visible) Render(); }).CallDeferred();

    private void Render()
    {
        _things.Clear();
        foreach (var slot in _finds) slot.QueueFree();
        _finds.Clear();
        foreach (var (view, wire) in Things(null))
        {
            var slot = SlotScene.Instantiate<ItemSlot>();
            GetNode<Control>("%Finds").AddChild(slot);
            slot.Show(view);
            wire(slot);
            _finds.Add(slot);
        }
        foreach (var (banner, hero) in _banners.Zip(_session.Heroes))
        {
            bool takes = _lifted is { } held && held.Hero != hero.Id && _session.RoomFor(hero, held.Item, 1) > 0;
            banner.Present(hero, _session.LoadOf(hero, takes ? _session.BulkOf(_lifted!.Item) * _session.RoomFor(hero, _lifted.Item, _lifted.Count) : 0));
            banner.Fill(Things(hero.Id));
            banner.Disabled = _lifted != null && !takes;
            banner.FocusMode = takes ? Control.FocusModeEnum.All : Control.FocusModeEnum.None;
        }
        bool finds = _session.Finds.Count > 0;
        GetNode<Control>("%FindsPart").Visible = finds || _lifted != null;
        _takeAll.Visible = finds && _lifted == null;
        _leave.Visible = _lifted is { } lifted && _session.MayLeave(lifted.Item);
        _hand.Visible = _lifted != null;
        if (_lifted != null) _hand.Texture = LootIcons.For(_lifted.Item, Goods, Gear);
        Focus();
        ShowItem();
    }

    private IEnumerable<(SlotView, Action<ItemSlot>)> Things(string? hero)
        => (hero == null ? _session.Finds : _session.PackOf(hero)).OrderBy(item => _session.NameOf(item.Key)).Select(item => (
            new SlotView(LootIcons.For(item.Key, Goods, Gear), item.Value), (Action<ItemSlot>)(slot => Wire(slot, new(hero, item.Key, item.Value)))));

    private void Wire(ItemSlot slot, Holding held)
    {
        _things[slot] = held;
        slot.FocusMode = _lifted == null ? Control.FocusModeEnum.All : Control.FocusModeEnum.None;
        slot.MouseFilter = _lifted == null ? Control.MouseFilterEnum.Stop : Control.MouseFilterEnum.Ignore;
        slot.Lifted = _lifted != null && (held.Hero, held.Item) == (_lifted.Hero, _lifted.Item);
        slot.Pressed += () => { _lit = held; Lift(one: false); };
        slot.MouseEntered += () => { if (slot.FocusMode == Control.FocusModeEnum.All) slot.GrabFocus(); };
        slot.FocusEntered += () => { (_lit, slot.Lit) = (held, true); ShowItem(); };
        slot.FocusExited += () => slot.Lit = false;
    }

    /// <summary>The same item again, or the next best.</summary>
    private void Focus()
    {
        Control? next = _lifted != null ? _banners.FirstOrDefault(banner => banner.FocusMode == Control.FocusModeEnum.All) ?? (Control?)(_leave.Visible ? _leave : null)
            : _things.FirstOrDefault(thing => (thing.Value.Hero, thing.Value.Item) == (_lit?.Hero, _lit?.Item)).Key ?? _things.Keys.FirstOrDefault();
        if (next == null) _lit = null;
        UiFocus.Grab(next);
    }

    private void ShowItem()
    {
        var shown = _lifted ?? _lit;
        GetNode<Label>("%ItemName").Text = shown == null ? "" : shown.Count > 1 && _lifted != null ? $"{_session.NameOf(shown.Item)} x{shown.Count}" : _session.NameOf(shown.Item);
        GetNode<Label>("%ItemBulk").Text = shown == null ? "" : $"Bulk {LootCounts.BulkText(_session.BulkOf(shown.Item))}";
        GetNode<Label>("%ItemNote").Text = WhyNot ?? "";
        RenderHints();
    }

    private void RenderHints()
    {
        var hints = new List<(StringName, string)>();
        if (_lifted != null) hints.AddRange([(InputNames.UiAccept, GiveCaption), (InputNames.UiCancel, BackCaption)]);
        else
        {
            if (_things.Count > 0) hints.AddRange([(InputNames.UiAccept, LiftCaption), (InputNames.MenuGive, LiftOneCaption)]);
            if (WhyNot == "") hints.Add((InputNames.SetupConfirm, EquipCaption));
            hints.Add((InputNames.UiCancel, _session.Finds.Keys.Any(_session.MayLeave) ? LeaveCaption : CloseCaption));
        }
        _hints.Show(hints);
    }
}
