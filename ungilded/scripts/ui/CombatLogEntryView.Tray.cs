using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>A stretch of a finished line, placed from the top left of the tray's first line.</summary>
/// <param name="Own">False for the lines under the roll's own.</param>
public readonly record struct TraySpan(Vector2 At, float Width, LogSpan Span, bool Own);

/// <summary>The place an entry opens for the roll tray: the roll's own line and those under it stay unprinted, and the
/// tray takes their room.</summary>
public partial class CombatLogEntryView
{
    private readonly List<TraySpan> _rest = new();
    private LogDetail? _trayFor;
    private int _trayLine, _openLines;
    private float _trayHeight;

    /// <summary>What the entry prints in the tray's place once it closes.</summary>
    public IReadOnlyList<TraySpan> Rest => _rest;

    /// <summary>The height of the lines over the tray, and of those in its place.</summary>
    public float OpenHeight => _openLines * LineHeight;
    public float RestHeight => Mathf.Max(1, PrintedLines.Count - _openLines) * LineHeight;

    public float DrawnLine => LineHeight;
    public float Ascent => _regular.GetAscent(_size);
    public int TextSize => _size;
    public Font FontOf(bool bold) => bold ? _bold : _regular;

    /// <summary>Leave the place of <paramref name="line"/> open; null prints the whole entry again. Render follows.</summary>
    public void OpenTray(LogDetail? line, float height = 0) => (_trayFor, _trayHeight) = (line, height);

    public void SizeTray(float height)
    {
        _trayHeight = height;
        CustomMinimumSize = new Vector2(0, OpenHeight + height);
    }

    /// <summary>The line the roll prints, or the one it will print once its die has landed.</summary>
    private int TrayLine(CombatLogFormat format)
    {
        int at = Find(_lines);
        if (at >= 0) return at;
        at = Find(CombatLogSentence.Write(format, Title, Details.TakeWhile(line => !ReferenceEquals(line, _trayFor)).Append(_trayFor!).ToList()));
        return at < 0 ? _lines.Count : Mathf.Min(at, _lines.Count);
    }

    private int Find(IReadOnlyList<LogLine> lines)
    {
        for (int i = 0; i < lines.Count; i++) if (lines[i].Sources.Contains(_trayFor!, ReferenceEqualityComparer.Instance)) return i;
        return -1;
    }
}
