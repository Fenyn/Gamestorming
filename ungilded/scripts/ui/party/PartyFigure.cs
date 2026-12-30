using System;
using Godot;
using PF2e.Core;
using Ungilded.Data;

namespace Ungilded.UI;

/// <summary>Where a figure stands on the menu and how it is lit. Feet and plate are in the figure's
/// parent.</summary>
public readonly record struct FigureSpot(Vector2 Feet, float Scale, float Shade, Vector2 PlateTop, float PlateWidth, float PlateAlpha);

/// <summary>One hero on the party menu: the sprite at rest facing the player, or the body on the floor
/// at 0 HP, with the plate under it.</summary>
public partial class PartyFigure : Control
{
    private const string FrontView = "_front";

    [Export] public float SwapSeconds { get; set; }
    /// <summary>A body on the floor is wider than a standing one. Its scale is the spot's times this.</summary>
    [Export] public float DownedScale { get; set; }
    /// <summary>The part of the sprite the mouse can point at, standing and on the floor, in sprite pixels.</summary>
    [Export] public Vector2 StandingPixels { get; set; }
    [Export] public Vector2 DownedPixels { get; set; }
    /// <summary>Space between the head and a number that has risen above it.</summary>
    [Export] public float PopGap { get; set; }
    [Export] public float PopRise { get; set; }
    [Export] public float PopSeconds { get; set; }
    /// <summary>How long an outcome in words stays before it fades.</summary>
    [Export] public float PopHoldSeconds { get; set; }
    /// <summary>How high a change makes the figure hop, in sprite pixels, and how bright it flashes.</summary>
    [Export] public float HopPixels { get; set; }
    [Export] public float Flash { get; set; }

    public event Action? Hovered;
    public event Action? Clicked;

    private AnimatedSprite2D _body = null!;
    private Control _hit = null!;
    private Label _pop = null!;
    private Tween? _swap, _popping, _entering, _reacting;
    private FigureSpot _spot;

    public ICharacter Hero { get; private set; } = null!;
    public HeroPlate Plate { get; private set; } = null!;
    public bool Downed => Hero.Health.CurrentHP <= 0;
    public string Clip => _body.Animation;
    public string PopText => _pop.Visible ? _pop.Text : "";

    public override void _Ready()
    {
        _body = GetNode<AnimatedSprite2D>("%Body");
        _hit = GetNode<Control>("%Hit");
        _pop = GetNode<Label>("%Pop");
        Plate = GetNode<HeroPlate>("%Plate");
        _pop.Hide();
        foreach (var control in new[] { _hit, Plate })
        {
            control.MouseEntered += () => Hovered?.Invoke();
            control.GuiInput += e =>
            {
                if (e is InputEventMouseButton { ButtonIndex: MouseButton.Left, Pressed: true }) Clicked?.Invoke();
            };
        }
    }

    public void SetHero(ICharacter hero)
    {
        Hero = hero;
        RefreshPose();
    }

    /// <summary>Draw the plate, and the body in gray for a dead hero.</summary>
    public void ShowPlate(int gain, Texture2D? icon, string? count, string mark)
    {
        Plate.Show(Hero, gain, icon, count, mark);
        Plate.Drain(_body);
    }

    /// <summary>Stand, or lie at 0 HP.</summary>
    public void RefreshPose()
    {
        if (EnemySpriteMap.Definition(HeroSpriteMap.FolderFor(Hero.Id)) is not { Frames: { } frames } art) return;
        StringName front = art.ViewClip(art.EaseIdleAnimation, FrontView);
        StringName clip = Downed && frames.HasAnimation(art.DownedAnimation) ? art.DownedAnimation
            : frames.HasAnimation(front) ? front : art.IdleAnimation;
        if (_body.SpriteFrames == frames && _body.Animation == clip) return;
        _body.SpriteFrames = frames;
        var size = frames.GetFrameTexture(clip, 0).GetSize();
        _body.Centered = false;
        _body.Offset = new Vector2(-(art.GroundAnchorX < 0 ? size.X / 2 : art.GroundAnchorX), art.FootMarginPixels - size.Y);
        _body.Play(clip);
        if (_spot.Scale > 0) Place(_spot, animate: false);
    }

    /// <summary>Move to <paramref name="spot"/>, at once or over <see cref="SwapSeconds"/>.</summary>
    public void Place(FigureSpot spot, bool animate)
    {
        _spot = spot;
        _swap?.Kill();
        _entering?.Kill();
        Modulate = Colors.White;
        float scale = spot.Scale * (Downed ? DownedScale : 1f);
        var reach = (Downed ? DownedPixels : StandingPixels) * scale;
        (_hit.Size, _hit.Position) = (reach, new Vector2(-reach.X / 2, -reach.Y));
        var shade = new Color(spot.Shade, spot.Shade, spot.Shade);
        var plate = spot.PlateTop - spot.Feet - new Vector2(spot.PlateWidth / 2, 0);
        var clear = new Color(1, 1, 1, spot.PlateAlpha);
        Plate.Size = Plate.CustomMinimumSize = new Vector2(spot.PlateWidth, 0);
        if (!animate)
        {
            (Position, _body.Scale, _body.Modulate) = (spot.Feet, Vector2.One * scale, shade);
            (Plate.Position, Plate.Modulate) = (plate, clear);
            return;
        }
        _swap = CreateTween().SetParallel().SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
        _swap.TweenProperty(this, "position", spot.Feet, SwapSeconds);
        _swap.TweenProperty(_body, "scale", Vector2.One * scale, SwapSeconds);
        _swap.TweenProperty(_body, "modulate", shade, SwapSeconds);
        _swap.TweenProperty(Plate, "position", plate, SwapSeconds);
        _swap.TweenProperty(Plate, "modulate", clear, SwapSeconds);
    }

    /// <summary>Come in from the right, after <paramref name="turn"/> others.</summary>
    public void Enter(int turn)
    {
        _entering?.Kill();
        float seconds = MenuMotion.Seconds(this, "slide"), wait = turn * MenuMotion.Seconds(this, "stagger");
        Position = _spot.Feet + new Vector2(MenuMotion.Pixels(this, "figure_pixels"), 0);
        Modulate = Colors.Transparent;
        _entering = CreateTween().SetParallel().SetTrans(Tween.TransitionType.Cubic).SetEase(Tween.EaseType.Out);
        _entering.TweenProperty(this, "position", _spot.Feet, seconds).SetDelay(wait);
        _entering.TweenProperty(this, "modulate", Colors.White, seconds).SetDelay(wait);
    }

    /// <summary>A short hop and a flash, for a change to this hero.</summary>
    public void React()
    {
        _reacting?.Kill();
        float up = MenuMotion.Seconds(this, "hop_up"), down = MenuMotion.Seconds(this, "hop_down");
        SelfFlash(Flash);
        _reacting = CreateTween();
        _reacting.TweenProperty(_body, "position:y", -HopPixels * _spot.Scale, up).SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.Out);
        _reacting.TweenProperty(_body, "position:y", 0f, down).SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.In);
        _reacting.Parallel().TweenMethod(Callable.From<float>(SelfFlash), Flash, 1f, down);
    }

    /// <summary>The hop, with motes of light rising around the hero.</summary>
    public void Celebrate()
    {
        React();
        var motes = GetNode<CpuParticles2D>("%Motes");
        motes.Scale = _body.Scale;
        motes.Restart();
    }

    private void SelfFlash(float light) => _body.SelfModulate = new Color(light, light, light);

    /// <summary>Raise <paramref name="text"/> above the figure's own head, inside the screen.</summary>
    /// <param name="bad">Red, for HP lost or a check that failed.</param>
    /// <param name="hold">Stay for <see cref="PopHoldSeconds"/>, or until <see cref="ClearPop"/>.</param>
    public void Pop(string text, bool bad = false, bool hold = false)
    {
        _popping?.Kill();
        _pop.ThemeTypeVariation = bad ? ThemeNames.PartyPopBad : ThemeNames.PartyPop;
        _pop.Text = text;
        _pop.Modulate = Colors.White;
        _pop.ResetSize();
        // The menu fills the screen from 0, so the figure's own position is its place on the screen.
        float top = Mathf.Max(-_spot.Feet.Y, _hit.Position.Y - PopGap - _pop.Size.Y);
        var above = new Vector2(-_pop.Size.X / 2, top);
        _pop.Position = above + new Vector2(0, PopRise);
        _pop.Show();
        _popping = CreateTween();
        _popping.TweenProperty(_pop, "position", above, PopSeconds).SetEase(Tween.EaseType.Out).SetTrans(Tween.TransitionType.Cubic);
        if (hold) _popping.TweenInterval(PopHoldSeconds);
        _popping.TweenProperty(_pop, "modulate:a", 0f, PopSeconds / 2);
        _popping.TweenCallback(Callable.From(_pop.Hide));
    }

    public void ClearPop()
    {
        _popping?.Kill();
        _pop.Hide();
    }
}
