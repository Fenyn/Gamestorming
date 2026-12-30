using System;

namespace Ungilded.Homestead;

/// <summary>The day and the minute. Days count from 1, minutes from midnight.</summary>
public sealed class DayClock
{
    public static readonly string[] Weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

    private readonly ClockData _data;
    private double _carried;

    public DayClock(ClockData data)
    {
        _data = data;
        Minute = data.DayStart;
    }

    public int Day { get; private set; } = 1;
    public int Minute { get; private set; }

    /// <summary>The minute with the part of the next one that has passed.</summary>
    public double Exact => Minute + _carried;
    public bool DayOver => Minute >= _data.DayEnd;
    public int MinutesLeft => Math.Max(0, _data.DayEnd - Minute);

    /// <summary>Let real time pass. It stops at the end of the day, which the caller then ends.</summary>
    public void Tick(double seconds)
    {
        if (DayOver) return;
        _carried += seconds * _data.MinutesPerSecond;
        int whole = (int)_carried;
        _carried -= whole;
        Add(whole);
    }

    /// <summary>Add minutes up to the end of the day and give back the ones left over.</summary>
    public int Add(int minutes)
    {
        int now = Math.Min(minutes, MinutesLeft);
        Minute += now;
        if (DayOver) _carried = 0;
        return minutes - now;
    }

    /// <summary>The day of the week, 0 for Monday, which is day 1.</summary>
    public int Weekday => (Day - 1) % Weekdays.Length;

    public string DayText(int day) => $"{_data.Season} {day}";

    /// <summary>The time in steps of ten minutes.</summary>
    public string SteppedText => $"{Minute / 60:00}:{Minute % 60 / 10}0";
    public string TimeText => $"{Minute / 60:00}:{Minute % 60:00}";

    public void StartNextDay() => (Day, Minute, _carried) = (Day + 1, _data.DayStart, 0);

    public void Restore(int day, int minute) => (Day, Minute, _carried) = (Math.Max(1, day), Math.Clamp(minute, _data.DayStart, _data.DayEnd), 0);
}
