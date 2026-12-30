using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>A stretch of a printed line, placed from the top left of its entry.</summary>
public readonly record struct LogPlace(Vector2 At, float Width, LogSpan Span, LogLine Line);

/// <summary>The rolls on their way to an entry. The entry keeps the room of its finished lines and knows where each
/// word of them will stand, so a result can fly to its own place.</summary>
public partial class CombatLogEntryView
{
    private sealed record Expected(LogDetail Line, bool Shown, bool Played = false);

    private readonly Dictionary<LogDetail, Expected> _expected = new(ReferenceEqualityComparer.Instance);
    private List<LogPlace> _landing = new();
    private int _version, _landingVersion = -1;
    private float _reserved;

    /// <summary>The board is still busy with the action before this one, so the log does not show it yet.</summary>
    public bool Waiting { get; set; }

    /// <summary>Held details whose result is flying to this entry.</summary>
    public HashSet<LogDetail> Flying { get; } = new(ReferenceEqualityComparer.Instance);

    public float Ascent => _regular.GetAscent(_size);
    public int TextSize => _size;
    public Font FontOf(bool bold) => bold ? _bold : _regular;

    /// <summary>The damage or healing that follows <paramref name="line"/>, before the board has played it. Null takes it
    /// back. It prints once its roll has landed.</summary>
    public void Expect(LogDetail line, LogDetail? coming)
    {
        if (coming == null) _expected.Remove(line);
        else _expected[line] = new Expected(coming, _expected.TryGetValue(line, out var known) && known.Shown);
        _version++;
    }

    /// <summary>The board has played what follows <paramref name="line"/>. Its own line takes the place of the expected one,
    /// also while a later roll of the action still holds back the lines after it. </summary>
    public void Arrive(LogDetail line, LogDetail played)
    {
        if (!_expected.TryGetValue(line, out var coming) || coming.Played) return;
        _expected[line] = new Expected(played, true, Played: true);
        _version++;
    }

    public bool ExpectsAny => _expected.Count > 0;

    public void ForgetExpected()
    {
        _expected.Clear();
        _version++;
    }

    /// <summary>The roll of <paramref name="line"/> has landed: print it. Render follows.</summary>
    public void Land(LogDetail line)
    {
        Flying.Remove(line);
        Held.Remove(line);
        if (_expected.TryGetValue(line, out var coming)) _expected[line] = coming with { Shown = true };
    }

    /// <summary>Give up the kept room. The label measures its text a frame late, so its size stays until the next Render.</summary>
    public void EndReserve()
    {
        if (Flying.Count == 0) _reserved = 0;
    }

    /// <summary>Where each word will stand once every flying roll has landed. <paramref name="grown"/> is true when the
    /// entry has just taken more room for them.</summary>
    public IReadOnlyList<LogPlace> Landing(CombatLogFormat format, bool underHeading, out bool grown)
    {
        grown = false;
        if (_landingVersion == _version) return _landing;
        var places = new List<LogPlace>();
        int count = Lay(Compose(format, underHeading, Told(landed: true)), (_, _) => { }, () => { }, places.Add);
        (_landing, _landingVersion) = (places, _version);
        float room = count * LineHeight;
        if (Flying.Count > 0 && room > DrawnHeight)
        {
            _reserved = room;
            CustomMinimumSize = new Vector2(0, room);
            grown = true;
        }
        return _landing;
    }

    /// <summary>The details that print now, or that will once the flying rolls have landed.</summary>
    private List<LogDetail> Told(bool landed)
    {
        var told = new List<LogDetail>();
        foreach (var line in Details)
        {
            if (Held.Contains(line) && !(landed && Flying.Contains(line))) return told;
            if (_expected.Values.Any(coming => ReferenceEquals(coming.Line, line))) continue;
            told.Add(line);
            Follow(line);
        }
        foreach (var line in _expected.Keys) if (!Details.Contains(line, ReferenceEqualityComparer.Instance)) Follow(line);
        return told;

        void Follow(LogDetail line)
        {
            if (_expected.TryGetValue(line, out var coming) && (landed || coming.Shown)) told.Add(coming.Line);
        }
    }
}
