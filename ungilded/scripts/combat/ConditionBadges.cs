using System.Collections.Generic;
using Ungilded.UI;
using Godot;
using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>Where a unit's badges sit: right of its HP bar, or in a row over it.</summary>
public enum BadgeSpot { Right, Above }

/// <summary>
/// A unit's conditions beside its HP bar on the board: the same badges and values as its Timeline row, the
/// most urgent first, then "+N". Dying shows "value/threshold", where the threshold is the dying value that
/// kills (4, plus 1 for Diehard, less Doomed). The marks come from <see cref="ShownConditions"/> through
/// <see cref="Show"/>, so a badge appears when its event plays. The board's plate layout picks the spot and
/// the number of badges each frame (<see cref="Place"/>). A host can give the row a hover
/// (<see cref="CapHover"/>) that shows while the unit's dying value is capped; an empty hover shows nothing.
/// </summary>
public partial class ConditionBadges : Node3D
{
    [Export] public ConditionIconSet Icons { get; set; } = null!;
    [Export] public int MaxMarks { get; set; } = 3;
    /// <summary>Side of a badge beside a full-size bar, in interface pixels. It shrinks with the bar and
    /// snaps to whole multiples of the art.</summary>
    [Export] public float IconSide { get; set; } = 32;
    /// <summary>Pixels between the bar and the row, and between one badge and the next.</summary>
    [Export] public float Gap { get; set; } = 4;
    /// <summary>Pixels between a badge and its value.</summary>
    [Export] public float ValueGap { get; set; } = 1;

    private readonly List<Sprite3D> _icons = new();
    private readonly List<Label3D> _texts = new();
    private Control _hover = null!;
    private ICharacter? _character;
    private WorldHpBar? _bar;
    private IReadOnlyList<ConditionMarkView> _marks = System.Array.Empty<ConditionMarkView>();
    private BadgeSpot _spot;
    private int _count = 1;
    private bool _retired;

    /// <summary>The marks the row stands for, also the ones behind "+N".</summary>
    public IReadOnlyList<ConditionMarkView> Marks => _marks;

    /// <summary>Badges drawn now, without the "+N".</summary>
    public int Drawn => Visible ? _count : 0;
    public BadgeSpot Spot => _spot;

    /// <summary>The most badges this unit's row can hold.</summary>
    public int Most => System.Math.Min(_marks.Count, System.Math.Max(1, MaxMarks));

    /// <summary>"value/threshold" while the row shows Dying, else empty.</summary>
    public string DyingText => _marks.Count > 0 && IsDying(_marks[0]) ? ValueText(_marks[0]) : "";

    /// <summary>The hover over the row while the unit's dying value is capped (a house rule).</summary>
    public string CapHover { get; set; } = "";

    /// <summary>True while the cap hover is live over the row.</summary>
    public bool CapHoverShown => _hover.Visible;

    public bool Has(Condition condition)
    {
        foreach (var mark in _marks)
            if (mark.IconKey == condition.ToString()) return true;
        return false;
    }

    public override void _Ready()
    {
        var icon = GetNode<Sprite3D>("%BadgeIcon");
        var text = GetNode<Label3D>("%BadgeValue");
        text.Modulate = UiColors.Text;
        text.OutlineModulate = UiColors.Ink;
        _icons.Add(icon);
        _texts.Add(text);
        // One text for each badge, and one for "+N".
        while (_icons.Count < MaxMarks) _icons.Add(Copy(icon));
        while (_texts.Count < _icons.Count + 1) _texts.Add(Copy(text));
        _hover = GetNode<Control>("%BadgeHover");
        _hover.Visible = false;
        Visible = false;
    }

    private T Copy<T>(T part) where T : Node
    {
        var copy = (T)part.Duplicate();
        AddChild(copy);
        return copy;
    }

    public void Configure(ICharacter character, WorldHpBar bar)
    {
        _character = character;
        _bar = bar;
    }

    /// <summary>The conditions the board shows on the unit from now on.</summary>
    public void Show(IReadOnlyList<ConditionMarkView> marks)
    {
        _marks = marks;
        _count = Most;
        if (IsNodeReady()) Draw();
    }

    /// <summary>A dead unit's badges never return.</summary>
    public void Retire()
    {
        _retired = true;
        Visible = _hover.Visible = false;
    }

    public void SetTransparency(float transparency)
    {
        foreach (var icon in _icons) icon.Transparency = transparency;
        foreach (var text in _texts) text.Transparency = transparency;
    }

    /// <summary>True while the row has something to show and the bar it belongs to is on screen.</summary>
    public bool Wanted(Camera3D camera)
        => !_retired && _marks.Count > 0 && _bar is { Muted: false } bar && bar.IsVisibleInTree()
            && !camera.IsPositionBehind(bar.GlobalPosition);

    /// <summary>Draw the first <paramref name="count"/> badges at <paramref name="spot"/>.</summary>
    public void Place(BadgeSpot spot, int count)
    {
        _spot = spot;
        _count = System.Math.Clamp(count, 1, System.Math.Max(1, Most));
        Draw();
    }

    /// <summary>Screen rectangle of the row as drawn, or null while hidden.</summary>
    public Rect2? ScreenRect(Camera3D camera) => Visible && Wanted(camera) ? ScreenRect(camera, _spot, _count) : null;

    /// <summary>Screen rectangle the row would take at <paramref name="spot"/> with <paramref name="count"/> badges.</summary>
    public Rect2 ScreenRect(Camera3D camera, BadgeSpot spot, int count)
    {
        float side = Side, width = 0;
        for (int i = 0; i < count; i++) width += side + TextWidth(ValueText(_marks[i]), ValueGap) + Gap;
        string rest = ConditionMarkRow.Overflow(_marks.Count, count);
        width += rest.Length > 0 ? TextWidth(rest, 0) : -Gap;
        float height = Mathf.Max(side, _texts[0].FontSize + _texts[0].OutlineSize);
        var centre = camera.UnprojectPosition(_bar!.GlobalPosition);
        float half = _bar.ScreenWidth / 2 * _bar.Zoom;
        return spot == BadgeSpot.Right
            ? new Rect2(centre.X + half + Gap, centre.Y - height / 2, width, height)
            : new Rect2(centre.X - half, centre.Y - _bar.ScreenHeight / 2 * _bar.Zoom - Gap - height, width, height);
    }

    public override void _Process(double delta) => Draw();

    private void Draw()
    {
        var camera = GetViewport()?.GetCamera3D();
        float screen = GetViewport()?.GetVisibleRect().Size.Y ?? 0;
        Visible = camera != null && screen > 0 && Wanted(camera);
        if (!Visible)
        {
            _hover.Visible = false;
            return;
        }
        GlobalTransform = new Transform3D(camera!.GlobalBasis, _bar!.GlobalPosition);
        float pixel = 2f * Mathf.Tan(Mathf.DegToRad(camera.Fov) / 2f) / screen;
        float scale = GetViewport().GetFinalTransform().Scale.X;
        var origin = camera.UnprojectPosition(GlobalPosition);
        var rect = ScreenRect(camera, _spot, _count);
        float side = Side, x = rect.Position.X, middle = rect.GetCenter().Y;
        for (int i = 0; i < _icons.Count; i++)
        {
            bool shown = i < _count;
            _icons[i].Visible = shown;
            if (!shown) continue;
            var texture = Icons.Tile(_marks[i].IconKey);
            _icons[i].Texture = texture;
            float texels = (texture?.GetWidth() ?? 1) / side;
            _icons[i].PixelSize = pixel / texels;
            // The art's edges lie on whole screen pixels, so every art pixel keeps one size.
            var corner = new Vector2(Whole(x, scale), Whole(middle - side / 2, scale));
            _icons[i].Offset = Up(corner + Vector2.One * side / 2 - origin) * texels;
            x += side;
            x += Write(_texts[i], ValueText(_marks[i]), x + ValueGap, middle, origin, pixel) + Gap;
        }
        for (int i = _count; i < _texts.Count - 1; i++) _texts[i].Visible = false;
        Write(_texts[^1], ConditionMarkRow.Overflow(_marks.Count, _count), x, middle, origin, pixel);
        PlaceHover(rect);
    }

    /// <summary>Put <paramref name="text"/> with its left edge at <paramref name="left"/>. Returns the width it takes from the badge's edge.</summary>
    private float Write(Label3D label, string text, float left, float middle, Vector2 origin, float pixel)
    {
        label.Visible = text.Length > 0;
        if (!label.Visible) return 0;
        if (label.Text != text) label.Text = text;
        label.PixelSize = pixel;
        float width = TextWidth(text, 0);
        label.Offset = Up(new Vector2(left + width / 2, middle) - origin);
        return width + ValueGap;
    }

    /// <summary>The hover covers the row while the dying value is capped and the hover has text.</summary>
    private void PlaceHover(Rect2 rect)
    {
        _hover.Visible = CapHover.Length > 0 && DyingText.Length > 0
            && _character?.Health?.MaxDyingValue is int cap && cap < Threshold;
        if (!_hover.Visible) return;
        _hover.TooltipText = CapHover;
        _hover.Position = rect.Position;
        _hover.Size = rect.Size;
    }

    private int Threshold => _character?.Health?.DyingSystem?.DyingThreshold ?? PF2eRules.DyingThreshold;

    private static bool IsDying(ConditionMarkView mark) => mark.IconKey == nameof(Condition.Dying);

    private string ValueText(ConditionMarkView mark)
        => IsDying(mark) ? $"{mark.Value}/{Threshold}" : mark.Value > 0 ? mark.Value.ToString() : "";

    private float Side => PixelBadge.Snap(this, IconSide * (_bar?.Zoom ?? 1f));

    private float TextWidth(string text, float gap)
        => text.Length == 0 ? 0 : gap + Mathf.Ceil(_texts[0].Font.GetStringSize(text, HorizontalAlignment.Left, -1,
            _texts[0].FontSize).X + _texts[0].OutlineSize);

    private static float Whole(float value, float scale) => scale > 0 ? Mathf.Round(value * scale) / scale : value;

    /// <summary>Screen pixels, down positive, as a label offset, up positive.</summary>
    private static Vector2 Up(Vector2 screen) => new(screen.X, -screen.Y);
}
