using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Freeplay.Setup;

/// <summary>How a line of text is colored. <see cref="Open"/> is a choice still to make, in bold.</summary>
public enum SetupTone { Plain, Open, Dim, Muted, Up, Down }

/// <summary>What an option costs to use in a fight.</summary>
/// <param name="Most">The most actions, when the player picks how many to spend.</param>
public sealed record SetupCost(int Actions = 0, bool Reaction = false, int Most = 0);

/// <summary>One row or tile in a list of the party screen.</summary>
public sealed record SetupItem(string Key, string Text)
{
    /// <summary>Printed before the text, in a column of its own.</summary>
    public string Lead { get; init; } = "";
    /// <summary>Printed at the right edge.</summary>
    public string Note { get; init; } = "";
    public SetupTone Tone { get; init; }
    public SetupTone NoteTone { get; init; } = SetupTone.Muted;
    public Texture2D? Icon { get; init; }
    /// <summary>The face of another hero who uses this.</summary>
    public Texture2D? Face { get; init; }
    public SetupCost? Cost { get; init; }
    /// <summary>Ranks above untrained, or null to draw no marks.</summary>
    public int? Marks { get; init; }
    /// <summary>Numbers in columns of equal width at the right.</summary>
    public IReadOnlyList<string> Cells { get; init; } = [];
    public bool? Ticked { get; init; }
    public string Hover { get; init; } = "";
    /// <summary>The row can't be lit.</summary>
    public bool Idle { get; init; }
}

public sealed record SetupSection(string Heading, IReadOnlyList<SetupItem> Items)
{
    public string Note { get; init; } = "";
    public SetupTone NoteTone { get; init; } = SetupTone.Open;
    public int Columns { get; init; } = 1;
    /// <summary>Titles above the number columns of the rows.</summary>
    public IReadOnlyList<string> Cells { get; init; } = [];
}

/// <summary>A number now and after the lit option. <see cref="Change"/> is above 0 when it gets better.</summary>
public sealed record SetupFact(string Label, string Before, string After = "", int Change = 0);

/// <summary>A choice inside an option, such as a dragon or a domain.</summary>
public sealed record SetupGroup(string Key, string Heading, IReadOnlyList<SetupItem> Items)
{
    public int Columns { get; init; } = 2;
    /// <summary>How many of the items must be ticked.</summary>
    public int Need { get; init; } = 1;
}

/// <summary>What the middle panel shows about the lit option.</summary>
public sealed record SetupDetail(string Name, string Text)
{
    public SetupCost? Cost { get; init; }
    public string Tags { get; init; } = "";
    public IReadOnlyList<SetupFact> Facts { get; init; } = [];
    public IReadOnlyList<FreeplayRequirement> Requirements { get; init; } = [];
    public IReadOnlyList<string> Leads { get; init; } = [];
    public IReadOnlyList<SetupGroup> Groups { get; init; } = [];
    /// <summary>The words of the button, and whether it can be pressed.</summary>
    public string Action { get; init; } = "";
    public bool Enabled { get; init; }
}

/// <summary>The choices ticked inside the lit option, before it is chosen.</summary>
public sealed class SetupDraft
{
    private readonly Dictionary<string, List<string>> _picks = new();

    public IReadOnlyList<string> All(string group) => _picks.TryGetValue(group, out var picks) ? picks : [];
    public string? One(string group) => All(group).FirstOrDefault();
    public bool Has(string group) => _picks.ContainsKey(group);
    public void Set(string group, IEnumerable<string> picks) => _picks[group] = picks.ToList();

    /// <summary>Tick or clear an item. The last one gives way when the group is full and takes one.</summary>
    public void Toggle(string group, string key, int need)
    {
        if (!_picks.TryGetValue(group, out var picks)) _picks[group] = picks = new();
        if (need == 1) { picks.Clear(); picks.Add(key); return; }
        if (!picks.Remove(key) && picks.Count < need) picks.Add(key);
    }
}

/// <summary>A place on the left panel that takes a choice, with everything the middle panel shows for it.</summary>
public abstract class SetupSlot(SetupState state, string key)
{
    protected SetupState State => state;
    public string Key => key;
    public abstract SetupItem Row { get; }
    public abstract string Title { get; }
    public virtual string Note => "";
    /// <summary>A choice is missing here, and the hero can make it now.</summary>
    public virtual bool Open => false;
    /// <summary>A choice is made here.</summary>
    public virtual bool Filled => !Open;
    /// <summary>The choice is confirmed and can't change.</summary>
    public virtual bool Locked => false;
    /// <summary>A departure confirms the choice.</summary>
    public virtual bool Permanent => false;
    /// <summary>The options are ticked, not chosen one at a time.</summary>
    public virtual bool Ticks => false;
    /// <summary>A press on an option takes it, with the mouse too.</summary>
    public virtual bool AtOnce => false;
    public abstract IReadOnlyList<SetupSection> Choices(SetupDraft draft);
    /// <summary>The option to light first.</summary>
    public abstract string? Current { get; }
    public abstract SetupDetail Detail(string choice, SetupDraft draft);
    /// <summary>Do what the button says. False when nothing changed.</summary>
    public abstract bool Act(string choice, SetupDraft draft);
    public virtual void Tick(string choice, SetupDraft draft) { }
}

public sealed record SetupSlotGroup(string Heading, IReadOnlyList<SetupSlot> Slots)
{
    public string Note { get; init; } = "";
    public SetupTone NoteTone { get; init; } = SetupTone.Open;
    public int Columns { get; init; } = 1;
    /// <summary>Rows with no choice behind them.</summary>
    public IReadOnlyList<SetupItem> Idle { get; init; } = [];
}

public static class SetupText
{
    public static string Signed(int value) => value.ToString("+0;-0;+0");
    public static string Left(int count) => $"{count} left";
    public static SetupFact Fact(string label, int before, int after, Func<int, string>? words = null)
        => new(label, (words ?? (n => n.ToString()))(before), (words ?? (n => n.ToString()))(after), after.CompareTo(before));
}
