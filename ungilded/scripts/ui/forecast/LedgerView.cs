using Godot;
using Ungilded.Combat;
using Ungilded.Knowledge;

namespace Ungilded.UI;

/// <summary>
/// One ledger: a bold title, then label/value lines. A roll lists the gate first, then base bonus vs base
/// defence, every modifier signed and coloured, the net, the d20 face needed, the degree split, and the flat
/// check. A result lists the damage parts, range and crit, or what each degree does. Only signed modifiers
/// take green or red.
/// </summary>
public partial class LedgerView : VBoxContainer
{
    [Export] public PackedScene? LineScene { get; set; }
    [Export] public ForecastPalette? Palette { get; set; }

    /// <summary>Width of the wrapped hover sentence under a flat check.</summary>
    [Export] public float NoteWidth { get; set; } = 300f;

    /// <summary>An attack's degrees by zone, crit failure first.</summary>
    [Export] public string[] AttackWords { get; set; } = { "Crit miss", "Miss", "Hit", "Crit hit" };

    /// <summary>A check's or a save's degrees by zone, crit failure first.</summary>
    [Export] public string[] CheckWords { get; set; } = { "Crit fail", "Failure", "Success", "Crit success" };

    [Export] public string NoEffect { get; set; } = "–";
    [Export] public string GateFormat { get; set; } = "If {0} succeeds";
    [Export] public string NetCaption { get; set; } = "Net";
    [Export] public string HitFaceCaption { get; set; } = "d20 to hit";
    [Export] public string CheckFaceCaption { get; set; } = "d20 to succeed";
    [Export] public string SaveFaceCaption { get; set; } = "d20 to save";

    private Label _title = null!;
    private VBoxContainer _lines = null!;

    public string TitleText => _title.Text;

    public override void _Ready()
    {
        _title = GetNode<Label>("%Title");
        _lines = GetNode<VBoxContainer>("%Lines");
    }

    private readonly System.Collections.Generic.List<Label> _captions = new();
    private bool _wrap;

    /// <summary>Fix the ledger's width; captions wrap when <paramref name="width"/> is the narrow two-column width.</summary>
    public void SetLineWidth(float width, bool wrap = false)
    {
        CustomMinimumSize = new Vector2(width, 0);
        _wrap = wrap;
        foreach (var caption in _captions)
            caption.AutowrapMode = wrap ? TextServer.AutowrapMode.WordSmart : TextServer.AutowrapMode.Off;
    }

    /// <param name="withNote">Print the flat check's hover sentence under it; the details panel leaves it to the warning's hover.</param>
    public void RenderRoll(RollStep step, bool withNote = true)
    {
        var l = step.Ledger;
        Clear(step.Label);
        if (l.Gate is { } gate)
            Line(string.Format(GateFormat, gate.Label), gate.ConditionalChance is { } c ? ForecastText.Percent(c) : BestiaryGate.Hidden, Palette!.Value);
        string roll = l.Side == RollSide.Save ? $"{l.RollLabel} {l.RollBase}" : $"{l.RollLabel} {ForecastText.Signed(l.RollBase)}";
        string defence = l.DefenceBase is { } d ? (l.Side == RollSide.Save ? ForecastText.Signed(d) : $"{d}") : BestiaryGate.Hidden;
        Line(roll, $"vs {l.DefenceLabel} {defence}", Palette!.Value);
        foreach (var mod in l.Mods) Line(mod.Label, ForecastText.Signed(mod.Value), Palette.Sign(mod.Value));
        if (l.Mods.Count > 0) Line(NetCaption, ForecastText.Signed(l.Net), Palette.Sign(l.Net));
        if (l.NeedFace is { } need)
            Line(l.Side switch { RollSide.Attack => HitFaceCaption, RollSide.Save => SaveFaceCaption, _ => CheckFaceCaption }, $"{need}+", Palette.Value);
        if (l.Bands is { } bands)
        {
            var words = l.Side == RollSide.Attack ? AttackWords : CheckWords;
            for (int zone = 3; zone >= 0; zone--)
                if (bands[zone] > 0) Line(words[zone], ForecastText.Percent(bands[zone]), Palette.Value);
        }
        if (l.FlatCheck is { } flat)
        {
            Line(flat.Tag, ForecastText.Percent(flat.PassChance), Palette.Value);
            if (withNote && flat.Note != null) Note(flat.Note);
        }
    }

    public void RenderResult(ResultBlock result, RollSide side)
    {
        Clear(result.LedgerTitle);
        foreach (var part in result.Parts) Line(part.Label, part.Amount, Palette!.Value);
        if (result.PerDegree is not { } perDegree) return;
        var words = side == RollSide.Attack ? AttackWords : CheckWords;
        for (int zone = 3; zone >= 0; zone--)
            Line(words[zone], perDegree[zone]?.Full ?? NoEffect, perDegree[zone] != null ? Palette!.Value : Palette!.Dim);
    }

    public void RenderFacts(string title, System.Collections.Generic.IReadOnlyList<JournalFact> facts)
    {
        Clear(title);
        foreach (var fact in facts)
        {
            var (caption, value) = fact.Split();
            var label = Line(caption, fact.Known ? JournalFact.BreakAtCommas(value) : CreatureFacts.Unknown, fact.Known ? Palette!.Value : Palette!.Dim);
            if (!fact.Wide) continue;
            label.SizeFlagsHorizontal = SizeFlags.ExpandFill;
            label.SizeFlagsStretchRatio = WideShare;
            label.AutowrapMode = TextServer.AutowrapMode.WordSmart;
        }
    }

    /// <summary>How much wider than its caption a long fact may run before it wraps.</summary>
    [Export] public float WideShare { get; set; } = 3f;

    public void Retitle(string title) => _title.Text = title;

    private void Clear(string title)
    {
        _title.Text = title;
        ForecastNodes.Clear(_lines);
        _captions.Clear();
    }

    private Label Line(string caption, string value, Color tone)
    {
        var line = LineScene!.Instantiate<HBoxContainer>();
        _lines.AddChild(line);
        var captionLabel = line.GetNode<Label>("%Caption");
        captionLabel.Text = caption;
        captionLabel.AutowrapMode = _wrap ? TextServer.AutowrapMode.WordSmart : TextServer.AutowrapMode.Off;
        _captions.Add(captionLabel);
        var label = line.GetNode<Label>("%Value");
        label.Text = value;
        label.AddThemeColorOverride("font_color", tone);
        return label;
    }

    private void Note(string text)
    {
        var note = new Label
        {
            Text = text, ThemeTypeVariation = ThemeNames.HintLabel, AutowrapMode = TextServer.AutowrapMode.WordSmart,
            CustomMinimumSize = new Vector2(NoteWidth, 0), MouseFilter = MouseFilterEnum.Ignore,
        };
        _lines.AddChild(note);
    }
}
