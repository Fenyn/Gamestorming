using System;
using Godot;
using PF2e.Core;
using Ungilded.Content;
using Ungilded.Data;
using Ungilded.UI;

namespace Ungilded.Freeplay.Setup;

/// <summary>A party member on a tall banner. The narrow scene has fewer parts, so every part is optional.</summary>
public partial class HeroBanner : Button
{
    /// <summary>The color at the top of the banner, by class.</summary>
    [Export] public Godot.Collections.Dictionary<string, Color> Tints { get; set; } = new();
    [Export] public Color Foot { get; set; }
    [Export] public Color DefaultTint { get; set; }
    /// <summary>How far down the class color fades out.</summary>
    [Export] public float FadeEnd { get; set; }
    [Export] public float BorderWidth { get; set; }

    public event Action? BuildRequested;

    private AnimatedSprite2D _body = null!;
    private Label _name = null!, _hp = null!, _armor = null!;
    private Button? _build;
    private bool _chosen;

    public bool Chosen
    {
        get => _chosen;
        set { _chosen = value; if (_build != null) _build.Visible = value; QueueRedraw(); }
    }
    public Button? BuildButton => _build;

    /// <summary>The player's own hero stands ready with their weapon, for the gear page. The others keep theirs on their backs.</summary>
    public bool ShowsArms { get; set; }
    /// <summary>The player's own hero stands in their outfit, for the page that changes it.</summary>
    public bool ShowsOutfit { get; set; }

    public override void _Ready()
    {
        (_body, _name, _hp, _armor) = (GetNode<AnimatedSprite2D>("%Body"), GetNode<Label>("%Name"), GetNode<Label>("%Hp"), GetNode<Label>("%Ac"));
        _build = GetNodeOrNull<Button>("%Build");
        if (_build != null) _build.Pressed += () => BuildRequested?.Invoke();
        FocusEntered += QueueRedraw;
        FocusExited += QueueRedraw;
    }

    /// <param name="heroId">Who stands on the banner.</param>
    /// <param name="wasId">The party member they would replace, or the same hero.</param>
    public void Present(SetupState state, int number, string heroId, string wasId)
    {
        GetNode<Label>("%Number").Text = $"{number}";
        var roster = FreeplayRoster.Find(heroId);
        var hero = state.HeroOf(heroId);
        var was = state.HeroOf(wasId);
        bool preview = heroId != wasId;
        Paint(Tints.TryGetValue(roster.Class, out var tint) ? tint : DefaultTint);
        if (heroId == OwnHero.Id) OwnHeroHands.Show(hero.Equipment);
        HeroPose.Show(_body, heroId, armed: ShowsArms && heroId == OwnHero.Id, outfit: ShowsOutfit);
        _name.Text = roster.Name;
        Number(_armor, GearReading.Of(hero).Ac, GearReading.Of(was).Ac, "");
        Number(_hp, hero.Health.MaxHP, was.Health.MaxHP, _build == null ? "" : " HP");
        int open = state.OpenChoices(heroId);
        GetNode<Control>("%Waiting").Visible = open > 0;
        string? absence = state.Standing.Absence(heroId);
        var rest = GetNode<FateMark>("%Fate");
        var fate = absence != null ? HeroFate.Resting : HeroFate.Well;
        rest.Present(fate);
        rest.Shade(_body, fate);
        TooltipText = absence ?? "";
        if (_build == null) { TooltipText = absence == null ? roster.Name : $"{roster.Name}\n{absence}"; return; }

        GetNode<Label>("%Choices").Text = open == 1 ? "1 choice" : $"{open} choices";
        var old = GetNode<Label>("%Was");
        (old.Text, old.Visible) = (FreeplayRoster.Find(wasId).Name, preview);
        old.Size = old.GetMinimumSize();
        GetNode<Label>("%Class").Text = $"{roster.Class} {state.Standing.Level(heroId)}";
        var bar = GetNode<ProgressBar>("%Experience");
        int? needed = state.Standing.ExperienceNeeded(heroId);
        (bar.MaxValue, bar.Value) = (needed ?? 1, needed == null ? 1 : state.Standing.Experience(heroId));
        bar.TooltipText = needed == null ? "" : $"XP {state.Standing.Experience(heroId)} / {needed}";
        string weapon = state.Standing.Weapon(heroId), armor = state.Standing.Armor(heroId), held = state.Standing.OffHand(heroId);
        bool both = hero.Equipment.MainHandWeapon?.Hands == PF2e.Data.HandRequirement.TwoHands;
        Gear("Weapon", GearPage.WeaponName(weapon), state.ItemIcon(weapon));
        Gear("Armor", GearPage.ArmorName(armor), state.ItemIcon(armor));
        Gear("OffHand", both ? "Two hands" : GearPage.OffHandName(held), both ? null : state.ItemIcon(held));
    }

    private void Gear(string part, string name, Texture2D? icon)
    {
        var row = GetNode($"%{part}");
        var label = row.GetNode<Label>("Name");
        label.ThemeTypeVariation = ThemeNames.SetupBody;
        bool fits = label.GetThemeFont("font").GetStringSize(name, fontSize: label.GetThemeFontSize("font_size")).X <= label.Size.X;
        (label.Text, label.ThemeTypeVariation) = (name, fits ? ThemeNames.SetupBody : ThemeNames.SetupSmall);
        row.GetNode<TextureRect>("Icon").Texture = icon;
    }

    private void Number(Label label, int now, int was, string unit)
    {
        label.Text = $"{now}{unit}";
        label.AddThemeColorOverride("font_color", SetupTones.Of(this, now > was ? SetupTone.Up : now < was ? SetupTone.Down : SetupTone.Plain));
    }

    private void Paint(Color tint) => GetNode<TextureRect>("%Tint").Texture = HeroPose.Backdrop(tint, Foot, FadeEnd);

    public override void _Draw()
    {
        if (!_chosen && !HasFocus()) return;
        DrawRect(new Rect2(Vector2.Zero, Size).Grow(BorderWidth / 2), GetThemeColor("lit_border", SetupTones.Type), false, BorderWidth);
    }
}
