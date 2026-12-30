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

    /// <summary>The strip behind a <see cref="Heavy"/> entry.</summary>
    [Export] public StyleBox HeavyPanel { get; set; } = null!;

    [ExportGroup("Inks")]
    [Export] public Color HeavyInk { get; set; } = Colors.White;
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
    private Font _regular = null!, _bold = null!;
    private int _size;

    /// <summary>True when the panel draws a rule above the entry, in the gap between actions.</summary>
    public bool Ruled { get; set; }

    /// <summary>A hero's death: bold, in one pale ink, on a strip.</summary>
    public bool Heavy
    {
        get => _heavy;
        set
        {
            _heavy = value;
            if (value) AddThemeStyleboxOverride("normal", HeavyPanel);
        }
    }

    private bool _heavy;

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

    public float DrawnHeight => Mathf.Max(PrintedLines.Count * LineHeight, _reserved);

    private float LineHeight => _regular.GetHeight(_size) + GetThemeConstant("line_separation");

    public override void _Ready()
    {
        _regular = GetThemeFont("normal_font");
        _bold = GetThemeFont("bold_font");
        _size = GetThemeFontSize("normal_font_size");
        GuiInput += input =>
        {
            if (input is InputEventMouseMotion motion) Hover(_figures.FirstOrDefault(f => f.Area.HasPoint(motion.Position)).Tip);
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
        _version++;
        Print(Compose(format, underHeading, Told(landed: false)));
        CustomMinimumSize = _reserved > 0 ? new Vector2(0, DrawnHeight) : Vector2.Zero;
    }

    private IReadOnlyList<LogLine> Compose(CombatLogFormat format, bool underHeading, IReadOnlyList<LogDetail> details)
    {
        var lines = CombatLogSentence.Write(format, Title, details, CombatLogSentence.ListsAttacks(Title, Details));
        // The fighter's name comes after the action's: "Strike: Aldric misses Rat A".
        var units = lines[0].Units;
        int at = units.TakeWhile(unit => unit.Spans[0].Ink == LogInk.Action).Count();
        if (underHeading && !Heavy && TurnActor != null && units.Count > at + 1 && units[at].Text == CombatLogFormat.ShortName(TurnActor))
            lines = lines.Skip(1).Prepend(lines[0] with { Units = units.Take(at).Append(Capital(units[at + 1])).Concat(units.Skip(at + 2)).ToList() }).ToList();
        return lines;
    }

    private static LogUnit Capital(LogUnit unit)
    {
        var first = unit.Spans[0];
        if (first.Text.Length == 0) return unit;
        return new LogUnit(unit.Spans.Skip(1).Prepend(first with { Text = char.ToUpperInvariant(first.Text[0]) + first.Text[1..] }).ToArray());
    }

    private void Print(IReadOnlyList<LogLine> lines)
    {
        Hover(null);
        _figures.Clear();
        Clear();
        var printed = new List<string>();
        Lay(lines, (index, depth) =>
        {
            if (index > 0) Newline();
            printed.Add("");
            if (depth > 0) AddText(new string(HardSpace, depth * IndentSpaces));
        }, () =>
        {
            AddText(" ");
            printed[^1] += " ";
        }, place =>
        {
            AddSpan(place.Span);
            if (place.Span.Tip != null) _figures.Add((new Rect2(place.At, place.Width, LineHeight), place.Span.Tip));
            printed[^1] += place.Span.Text.Replace(HardSpace, ' ');
        });
        PrintedLines = printed;
    }

    /// <summary>Break the lines to the entry's width. Returns how many it draws.</summary>
    /// <param name="start">A drawn line begins: its index and how deep it is set in.</param>
    private int Lay(IReadOnlyList<LogLine> lines, Action<int, int> start, Action gap, Action<LogPlace> span)
    {
        int count = 0;
        float space = Width(" ", false), indent = Width(new string(HardSpace, IndentSpaces), false);
        foreach (var line in lines)
        {
            int depth = line.Effect ? 1 : 0;
            float x = depth * indent;
            start(count++, depth);
            bool first = true;
            foreach (var unit in line.Units)
            {
                if (!first && x + space + unit.Spans.Sum(Width) > WrapWidth)
                {
                    x = (depth + 1) * indent;
                    start(count++, depth + 1);
                    first = true;
                }
                if (!first)
                {
                    gap();
                    x += space;
                }
                foreach (var part in unit.Spans)
                {
                    float width = Width(part);
                    span(new LogPlace(new Vector2(x, (count - 1) * LineHeight), width, part, line));
                    x += width;
                }
                first = false;
            }
        }
        return count;
    }

    private float Width(LogSpan span) => Width(span.Text, span.Bold || Heavy);

    private float Width(string text, bool bold)
        => (bold ? _bold : _regular).GetStringSize(text, HorizontalAlignment.Left, -1, _size).X;

    private void AddSpan(LogSpan span)
    {
        bool bold = span.Bold || Heavy;
        PushColor(Heavy ? HeavyInk : ColorOf(span.Ink));
        if (bold) PushBold();
        AddText(span.Text);
        if (bold) Pop();
        Pop();
    }
}
