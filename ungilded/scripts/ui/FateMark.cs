using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;

namespace Ungilded.UI;

public enum HeroFate { Well, Down, Dead, Resting }

/// <summary>The mark of a hero who is dead, down or resting, the same on every screen: a badge, a word, and the
/// look of the hero's own picture (<see cref="Shade"/>).</summary>
public partial class FateMark : HBoxContainer
{
    [Export] public ConditionIconSet Icons { get; set; } = null!;
    /// <summary>Takes the color out of a dead hero's picture.</summary>
    [Export] public ShaderMaterial Drained { get; set; } = null!;
    [Export] public Color DeadInk { get; set; } = Colors.White;
    [Export] public Color DownInk { get; set; } = Colors.White;
    [Export] public Color RestInk { get; set; } = Colors.White;
    [Export] public Color DeadShade { get; set; } = Colors.White;
    [Export] public Color DownShade { get; set; } = Colors.White;
    [Export] public Color RestShade { get; set; } = Colors.White;
    /// <summary>The word's size where a screen needs another one, or 0.</summary>
    [Export] public int WordSize { get; set; }
    [Export] public Font? WordFont { get; set; }
    [Export] public int BadgeSide { get; set; } = 32;

    private PixelBadge _badge = null!;
    private Label _word = null!;

    public HeroFate Fate { get; private set; }
    public string Word => _word.Text;

    public override void _Ready()
    {
        _badge = GetNode<PixelBadge>("%Badge");
        _word = GetNode<Label>("%Word");
        _badge.Side = BadgeSide;
        if (WordFont != null) _word.AddThemeFontOverride("font", WordFont);
        if (WordSize > 0) _word.AddThemeFontSizeOverride("font_size", WordSize);
        Present(HeroFate.Well);
    }

    /// <param name="word">The word beside the badge, or null for the fate's own.</param>
    /// <param name="hover">What is true of the hero now, or empty.</param>
    public void Present(HeroFate fate, string? word = null, string hover = "")
    {
        Fate = fate;
        Visible = fate != HeroFate.Well;
        _badge.Texture = fate switch { HeroFate.Dead => Icons.Tile("Dead"), HeroFate.Down => Icons.Tile("Dying"), _ => null };
        _badge.Visible = _badge.Texture != null;
        _word.Text = word ?? (fate == HeroFate.Well ? "" : $"{fate}");
        _word.Visible = _word.Text.Length > 0;
        _word.AddThemeColorOverride("font_color", fate switch { HeroFate.Dead => DeadInk, HeroFate.Down => DownInk, _ => RestInk });
        TooltipText = hover;
        MouseFilter = hover.Length > 0 ? MouseFilterEnum.Stop : MouseFilterEnum.Ignore;
    }

    /// <summary>Gray for the dead, dark for the down, faded for the resting, and as painted for the rest.</summary>
    public void Shade(CanvasItem picture, HeroFate fate)
    {
        Drain(picture, fate);
        picture.Modulate = fate switch { HeroFate.Dead => DeadShade, HeroFate.Down => DownShade, HeroFate.Resting => RestShade, _ => Colors.White };
    }

    /// <summary>Only the color, for a picture whose light its own screen sets.</summary>
    public void Drain(CanvasItem picture, HeroFate fate)
    {
        if (fate == HeroFate.Dead) picture.Material = Drained;
        else if (picture.Material == Drained) picture.Material = null;
    }

    public static HeroFate Of(ICharacter hero)
        => hero.Health?.IsDead == true ? HeroFate.Dead : hero.Health?.CurrentHP <= 0 ? HeroFate.Down : HeroFate.Well;

    /// <summary>"Fenwick", "Fenwick and Elara", "Fenwick, Elara and Grub".</summary>
    public static string Names(IEnumerable<string> names)
    {
        var all = names.ToList();
        return all.Count < 2 ? string.Concat(all) : $"{string.Join(", ", all.Take(all.Count - 1))} and {all[^1]}";
    }

    /// <summary>"Fenwick died", or empty when nobody did.</summary>
    public static string Died(IEnumerable<string> names) => Names(names) is { Length: > 0 } dead ? $"{dead} died" : "";
}
