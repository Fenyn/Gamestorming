using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>One action in the log, drawn from its <see cref="LogLine"/>s. The view breaks the lines
/// itself, because a roll or a name stays whole and a broken line hangs under its first word.</summary>
public partial class CombatLogEntryView : RichTextLabel
{
    /// <summary>The figure under the pointer, or null when the pointer leaves it.</summary>
    public event Action<CombatLogEntryView, LogTip?>? TipChanged;

    /// <summary>Widest line, in pixels.</summary>
    [Export] public float WrapWidth { get; set; } = 504f;

    /// <summary>Non-breaking spaces before a broken line and before an effect.</summary>
    [Export] public int IndentSpaces { get; set; } = 3;

    [ExportGroup("Inks")]
    [Export] public Color TextInk { get; set; } = Colors.White;
    [Export] public Color AllyInk { get; set; } = Colors.White;
    [Export] public Color EnemyInk { get; set; } = Colors.White;
    [Export] public Color CritInk { get; set; } = Colors.White;
    [Export] public Color HitInk { get; set; } = Colors.White;
    [Export] public Color MissInk { get; set; } = Colors.White;
    [Export] public Color HealInk { get; set; } = Colors.White;
    [Export] public Color ActionInk { get; set; } = Colors.White;

    private const char HardSpace = '\u00a0';
    private readonly List<(Rect2 Area, LogTip Tip)> _figures = new();
    private LogTip? _hovered;
    private IReadOnlyList<LogLine> _lines = Array.Empty<LogLine>();
    private Font _regular = null!, _bold = null!;
    private int _size;

    /// <summary>True when the panel draws a rule above the entry, in the gap between actions.</summary>
    public bool Ruled { get; set; }

    public LogDetail Title { get; private set; } = null!;
    public List<LogDetail> Details { get; } = new();

    /// <summary>Details whose die has not landed. The entry is printed up to the first of them.</summary>
    public HashSet<LogDetail> Held { get; } = new(ReferenceEqualityComparer.Instance);

    /// <summary>A movement line. The closed log leaves it to the history.</summary>
    public bool IsMove { get; private set; }

    /// <summary>The fighter whose turn it was.</summary>
    public string? TurnActor { get; private set; }

    /// <summary>The results and numbers with a hover, in reading order: where each is drawn, and its breakdown.</summary>
    public IReadOnlyList<(Rect2 Area, LogTip Tip)> Figures => _figures;

    /// <summary>The entry as printed, one string for each drawn line.</summary>
    public IReadOnlyList<string> PrintedLines { get; private set; } = Array.Empty<string>();

    public float DrawnHeight => PrintedLines.Count * LineHeight;

    private float LineHeight => _regular.GetHeight(_size) + GetThemeConstant("line_separation");

    public override void _Ready()
    {
        _regular = GetThemeFont("normal_font");
        _bold = GetThemeFont("bold_font");
        _size = GetThemeFontSize("normal_font_size");
        GuiInput += input =>
        {
            if (input is InputEventMouseMotion motion) Hover(_figures.FirstOrDefault(f => f.Area.End.Y <= OpenHeight + 1 && f.Area.HasPoint(motion.Position)).Tip);
        };
        MouseExited += () => Hover(null);
    }

    public void Configure(LogDetail title, string? turnActor, bool move)
    {
        Title = title;
        TurnActor = turnActor;
        IsMove = move;
    }

    private void Hover(LogTip? tip)
    {
        if (ReferenceEquals(tip, _hovered)) return;
        _hovered = tip;
        TipChanged?.Invoke(this, tip);
    }

    public Color ColorOf(LogInk ink) => ink switch
    {
        LogInk.Ally => AllyInk,
        LogInk.Enemy => EnemyInk,
        LogInk.Crit => CritInk,
        LogInk.Hit => HitInk,
        LogInk.Miss => MissInk,
        LogInk.Heal => HealInk,
        LogInk.Action => ActionInk,
        _ => TextInk,
    };

    /// <summary>Write the entry again. Under a turn heading the sentence leaves out the heading's fighter.</summary>
    public void Render(CombatLogFormat format, bool underHeading)
    {
        bool listed = CombatLogSentence.ListsAttacks(Title, Details);
        _lines = CombatLogSentence.Write(format, Title, Held.Count == 0 ? Details : Details.TakeWhile(line => !Held.Contains(line)).ToList(), listed);
        // The fighter's name comes after the action's: "Strike: Aldric misses Rat A".
        var units = _lines[0].Units;
        int at = units.TakeWhile(unit => unit.Spans[0].Ink == LogInk.Action).Count();
        if (underHeading && TurnActor != null && units.Count > at + 1 && units[at].Text == CombatLogFormat.ShortName(TurnActor))
            _lines = _lines.Skip(1).Prepend(_lines[0] with { Units = units.Take(at).Append(Capital(units[at + 1])).Concat(units.Skip(at + 2)).ToList() }).ToList();
        _trayLine = _trayFor == null ? _lines.Count : listed ? Mathf.Max(1, TrayLine(format)) : TrayLine(format);
        Print();
        CustomMinimumSize = _trayFor == null ? Vector2.Zero : new Vector2(0, OpenHeight + _trayHeight);
    }

    private static LogUnit Capital(LogUnit unit)
    {
        var first = unit.Spans[0];
        if (first.Text.Length == 0) return unit;
        return new LogUnit(unit.Spans.Skip(1).Prepend(first with { Text = char.ToUpperInvariant(first.Text[0]) + first.Text[1..] }).ToArray());
    }

    private void Print()
    {
        Hover(null);
        _figures.Clear();
        _rest.Clear();
        Clear();
        var printed = new List<string>();
        float space = Width(" ", false), indent = Width(new string(HardSpace, IndentSpaces), false);
        for (int index = 0; index < _lines.Count; index++)
        {
            var line = _lines[index];
            // The tray draws its own line and those under it.
            bool open = index < _trayLine;
            if (index == _trayLine) _openLines = printed.Count;
            int depth = line.Effect ? 1 : 0;
            float x = depth * indent;
            StartLine(depth, open);
            bool first = true;
            foreach (var unit in line.Units)
            {
                float width = unit.Spans.Sum(Width);
                if (!first && x + space + width > WrapWidth)
                {
                    x = (depth + 1) * indent;
                    StartLine(depth + 1, open);
                    first = true;
                }
                if (!first) { if (open) AddText(" "); printed[^1] += " "; x += space; }
                foreach (var span in unit.Spans)
                {
                    if (open) AddSpan(span);
                    else _rest.Add(new(new Vector2(x, (printed.Count - 1 - _openLines) * LineHeight), Width(span), span, index == _trayLine));
                    if (span.Tip != null)
                        _figures.Add((new Rect2(x, (printed.Count - 1) * LineHeight, Width(span), LineHeight), span.Tip));
                    x += Width(span);
                }
                printed[^1] += unit.Text.Replace(HardSpace, ' ');
                first = false;
            }
        }
        PrintedLines = printed;
        if (_trayLine >= _lines.Count) _openLines = printed.Count;

        void StartLine(int depth, bool open)
        {
            if (open && printed.Count > 0) Newline();
            printed.Add("");
            if (open && depth > 0) AddText(new string(HardSpace, depth * IndentSpaces));
        }
    }

    private float Width(LogSpan span) => Width(span.Text, span.Bold);

    private float Width(string text, bool bold)
        => (bold ? _bold : _regular).GetStringSize(text, HorizontalAlignment.Left, -1, _size).X;

    private void AddSpan(LogSpan span)
    {
        PushColor(ColorOf(span.Ink));
        if (span.Bold) PushBold();
        AddText(span.Text);
        if (span.Bold) Pop();
        Pop();
    }
}
