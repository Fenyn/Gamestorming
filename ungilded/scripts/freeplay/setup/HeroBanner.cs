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
    private const string FrontView = "_front";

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
        Pose(heroId);
        _name.Text = roster.Name;
        Number(_armor, GearReading.Of(hero).Ac, GearReading.Of(was).Ac, "");
        Number(_hp, hero.Health.MaxHP, was.Health.MaxHP, _build == null ? "" : " HP");
        int open = state.OpenChoices(heroId);
        GetNode<Control>("%Waiting").Visible = open > 0;
        if (_build == null) { TooltipText = roster.Name; return; }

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
        row.GetNode<Label>("Name").Text = name;
        row.GetNode<TextureRect>("Icon").Texture = icon;
    }

    private void Number(Label label, int now, int was, string unit)
    {
        label.Text = $"{now}{unit}";
        label.AddThemeColorOverride("font_color", SetupTones.Of(this, now > was ? SetupTone.Up : now < was ? SetupTone.Down : SetupTone.Plain));
    }

    private void Paint(Color tint) => GetNode<TextureRect>("%Tint").Texture = new GradientTexture2D
    {
        Gradient = new Gradient { Offsets = [0f, FadeEnd], Colors = [tint, Foot] }, FillFrom = Vector2.Zero, FillTo = Vector2.Down,
        Width = 4, Height = 256,
    };

    private void Pose(string heroId)
    {
        if (EnemySpriteMap.Definition(HeroSpriteMap.FolderFor(heroId)) is not { Frames: { } frames } art) { _body.Visible = false; return; }
        StringName front = art.ViewClip(art.EaseIdleAnimation, FrontView);
        StringName clip = frames.HasAnimation(front) ? front : art.IdleAnimation;
        _body.Visible = true;
        if (_body.SpriteFrames == frames && _body.Animation == clip) return;
        _body.SpriteFrames = frames;
        var size = frames.GetFrameTexture(clip, 0).GetSize();
        _body.Offset = new Vector2(-(art.GroundAnchorX < 0 ? size.X / 2 : art.GroundAnchorX), art.FootMarginPixels - size.Y);
        _body.Play(clip);
    }

    public override void _Draw()
    {
        if (!_chosen && !HasFocus()) return;
        DrawRect(new Rect2(Vector2.Zero, Size).Grow(BorderWidth / 2), GetThemeColor("lit_border", SetupTones.Type), false, BorderWidth);
    }
}
