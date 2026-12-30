using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;
using PF2e.Utilities;
using Ungilded.Freeplay.Setup;
using Ungilded.Homestead;
using Ungilded.UI;

namespace Ungilded.Freeplay;

/// <summary>A hero of the trip with their load and what they carry of the finds. While an item is lifted the whole banner is a button that
/// takes it.</summary>
public partial class PackBanner : Button
{
    [Export] public PackedScene SlotScene { get; set; } = null!;

    /// <summary>The color at the top of the banner, by class.</summary>
    [Export] public Godot.Collections.Dictionary<string, Color> Tints { get; set; } = new();
    [Export] public Color Foot { get; set; }
    [Export] public Color DefaultTint { get; set; }
    [Export] public float FadeEnd { get; set; }
    [Export] public float BorderWidth { get; set; }
    [Export] public Color Plain { get; set; }
    [Export] public Color Alert { get; set; }
    [Export] public string EncumberedWord { get; set; } = "";

    private readonly List<ItemSlot> _slots = new();

    public string HeroId { get; private set; } = "";
    public IReadOnlyList<ItemSlot> Slots => _slots;

    public override void _Ready()
    {
        FocusEntered += QueueRedraw;
        FocusExited += QueueRedraw;
        MouseEntered += () => { if (!Disabled && FocusMode == FocusModeEnum.All) GrabFocus(); };
    }

    public void Present(PF2eCharacter hero, CarriedLoad load)
    {
        HeroId = hero.Id;
        string cls = FreeplayRoster.Find(hero.Id).Class;
        GetNode<TextureRect>("%Tint").Texture = HeroPose.Backdrop(Tints.TryGetValue(cls, out var tint) ? tint : DefaultTint, Foot, FadeEnd);
        HeroPose.Show(GetNode<AnimatedSprite2D>("%Body"), hero.Id);
        GetNode<Label>("%Name").Text = hero.Name;
        var fate = hero.Health.IsDead ? HeroFate.Dead : HeroFate.Well;
        GetNode<FateMark>("%Fate").Present(fate);
        GetNode<FateMark>("%Fate").Shade(GetNode<AnimatedSprite2D>("%Body"), fate);
        ShowLoad(load);
    }

    /// <summary>The load they have, or would have with the lifted item.</summary>
    public void ShowLoad(CarriedLoad load)
    {
        bool over = load.State != CarriedLoadState.Fine;
        var bulk = GetNode<Label>("%Bulk");
        bulk.Text = $"Bulk {load.Bulk} / {load.MaximumLimit}";
        bulk.AddThemeColorOverride("font_color", over ? Alert : Plain);
        GetNode<Label>("%State").Text = over ? EncumberedWord : "";
        GetNode<LoadBar>("%Load").Present((float)load.Tenths / Math.Max(1, load.MaximumLimit * 10), over, (float)load.EncumberedLimit / Math.Max(1, load.MaximumLimit));
    }

    /// <summary>Put up a slot for each thing in the pack.</summary>
    public void Fill(IEnumerable<(SlotView View, Action<ItemSlot> Wire)> items)
    {
        foreach (var slot in _slots) slot.QueueFree();
        _slots.Clear();
        foreach (var (view, wire) in items)
        {
            var slot = SlotScene.Instantiate<ItemSlot>();
            GetNode<Control>("%Loot").AddChild(slot);
            slot.Show(view);
            wire(slot);
            _slots.Add(slot);
        }
    }

    public override void _Draw()
    {
        if (HasFocus()) DrawRect(new Rect2(Vector2.Zero, Size).Grow(BorderWidth / 2), GetThemeColor("lit_border", SetupTones.Type), false, BorderWidth);
    }
}
