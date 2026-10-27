using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>
/// One roll row in fixed columns: name and dim effective defence over the outcome strip, the big chance on the
/// strip's baseline, the result cell (caption over value) and the warning gutter. Strip labels under a save
/// or a skill strip name what each degree does. A row with a result and no roll (a heal) shows only the result
/// cell, at the same x. Hovering the row raises <see cref="Hovered"/>; hovering the result cell raises
/// <see cref="ResultHovered"/>.
/// </summary>
public partial class RollRow : HBoxContainer
{
    [Signal] public delegate void HoveredEventHandler(RollRow row, bool inside);
    [Signal] public delegate void ResultHoveredEventHandler(bool inside);

    [Export] public PackedScene? WarningScene { get; set; }

    /// <summary>Least gap between a strip label and the next labelled segment.</summary>
    [Export] public float SegmentLabelGap { get; set; } = 6f;

    private Label _name = null!;
    private Label _defence = null!;
    private Label _chance = null!;
    private Control _segmentLabels = null!;
    private Control _resultCell = null!;
    private Label _caption = null!;
    private Label _valueBig = null!;
    private Label _valueSmall = null!;
    private VBoxContainer _warnings = null!;
    private readonly List<Label> _texts = new();
    private readonly List<string> _warningTexts = new();
    private readonly List<string> _segmentTexts = new();

    public OddsStrip Strip { get; private set; } = null!;
    public Control ResultCell => _resultCell;

    public string NameText => _name.Text;
    public string DefenceText => _defence.Text;
    public string ChanceText => _chance.Text;
    public string CaptionText => _caption.Visible ? _caption.Text : "";
    public string ValueText => _valueBig.Visible ? _valueBig.Text : _valueSmall.Visible ? _valueSmall.Text : "";
    public IReadOnlyList<string> WarningTexts => _warningTexts;
    public IReadOnlyList<string> SegmentTexts => _segmentTexts;

    public override void _Ready()
    {
        _name = GetNode<Label>("%Name");
        _defence = GetNode<Label>("%Defence");
        _chance = GetNode<Label>("%Chance");
        _segmentLabels = GetNode<Control>("%SegmentLabels");
        _resultCell = GetNode<Control>("%ResultCell");
        _caption = GetNode<Label>("%Caption");
        _valueBig = GetNode<Label>("%ValueBig");
        _valueSmall = GetNode<Label>("%ValueSmall");
        _warnings = GetNode<VBoxContainer>("%Warnings");
        Strip = GetNode<OddsStrip>("%Strip");
        MouseEntered += () => EmitSignal(SignalName.Hovered, this, true);
        MouseExited += () => EmitSignal(SignalName.Hovered, this, false);
        _resultCell.MouseEntered += () => EmitSignal(SignalName.ResultHovered, true);
        _resultCell.MouseExited += () => EmitSignal(SignalName.ResultHovered, false);
    }

    /// <param name="result">The action's result, given to the row of the roll that decides it; null elsewhere.</param>
    public void Render(RollStep? step, ResultBlock? result, IEnumerable<Warning> warnings, Color labelTone)
    {
        Visible = step != null || result != null;
        ForecastNodes.Clear(_warnings);
        ForecastNodes.Clear(_segmentLabels);
        _texts.Clear();
        _warningTexts.Clear();
        _segmentTexts.Clear();
        _name.Text = step?.Label ?? "";
        _defence.Text = step?.DefenceText ?? "";
        _chance.Text = step == null ? "" : step.Chance is { } chance ? ForecastText.Percent(chance) : BestiaryGate.Hidden;
        Strip.Visible = step != null;
        Strip.SetBands(step?.Bands);
        if (!Visible) return;
        if (step != null) _texts.AddRange(new[] { _name, _defence, _chance });
        RenderResult(result);
        foreach (var warning in warnings)
        {
            var item = WarningScene!.Instantiate<Control>();
            _warnings.AddChild(item);
            var text = item.GetNode<Label>("%Text");
            text.Text = warning.Text;
            item.GetNode<WarningGlyph>("%Glyph").Kind = warning.Kind;
            item.TooltipText = warning.Hover;
            _texts.Add(text);
            _warningTexts.Add(warning.Text);
        }
        _segmentLabels.Visible = step != null && result is { LabelStrip: true, PerDegree: not null } && step.Bands != null;
        if (_segmentLabels.Visible) RenderSegmentLabels(result!.PerDegree!, labelTone);
    }

    /// <summary>The visible text items of this row, for the clutter count.</summary>
    public IEnumerable<string> Texts => Visible ? _texts.Where(t => t.Visible && t.Text.Length > 0).Select(t => t.Text) : Enumerable.Empty<string>();

    private void RenderResult(ResultBlock? result)
    {
        bool range = result?.DamageMin != null && result.DamageMax != null;
        bool effect = !range && result?.Effect != null;
        _caption.Visible = range || effect;
        _valueBig.Visible = range;
        _valueSmall.Visible = effect;
        if (!_caption.Visible) return;
        _caption.Text = result!.RestCaption;
        _texts.Add(_caption);
        if (range)
        {
            _valueBig.Text = ForecastText.Range(result.DamageMin!.Value, result.DamageMax!.Value);
            _texts.Add(_valueBig);
        }
        else
        {
            _valueSmall.Text = result.Effect;
            _texts.Add(_valueSmall);
        }
    }

    /// <summary>Each degree with its own effect gets its short label, left-aligned to its segment. A label that
    /// would run into the next labelled segment is dropped; the hover still lists it.</summary>
    private void RenderSegmentLabels(IReadOnlyList<DegreeEffect?> perDegree, Color tone)
    {
        var shown = new List<(int Zone, float Left)>();
        for (int zone = 0; zone < 4; zone++)
        {
            var (left, right) = Strip.Segment(zone);
            if (right > left && perDegree[zone] != null) shown.Add((zone, left));
        }
        for (int i = 0; i < shown.Count; i++)
        {
            float limit = i + 1 < shown.Count ? shown[i + 1].Left - SegmentLabelGap : _segmentLabels.CustomMinimumSize.X;
            var label = new Label { Text = perDegree[shown[i].Zone]!.Short, MouseFilter = MouseFilterEnum.Ignore };
            label.AddThemeColorOverride("font_color", tone);
            _segmentLabels.AddChild(label);
            float width = label.GetCombinedMinimumSize().X;
            if (shown[i].Left + width > limit)
            {
                label.QueueFree();
                continue;
            }
            label.Position = new Vector2(Mathf.Round(shown[i].Left), 0);
            _texts.Add(label);
            _segmentTexts.Add(label.Text);
        }
    }
}
