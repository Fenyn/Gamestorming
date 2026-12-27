using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Story;

/// <summary>Stand-in field with no scene and no walker: each time the director hands the party back
/// it fires the next trigger of its list, so a headless run plays every triggered beat in order.
/// Logs each call like <see cref="StubEncounterRunner"/>.</summary>
public sealed class ScriptedFieldStage : IFieldStage
{
    /// <summary>Every call in order: "field open", "field suspend", "field resume", "field close".</summary>
    public List<string> Calls { get; } = new();

    /// <summary>Fires with each entry as it is added to <see cref="Calls"/>.</summary>
    public event Action<string>? Called;

    public event Action<string>? Triggered;
    public event Action? Left;

    /// <summary>The scripted field has no exits, so a way out is never refused.</summary>
    public event Action? LeaveRefused { add { } remove { } }

    /// <summary>The scripted field has no roamers and no gates.</summary>
    public event Action<Ungilded.Content.FieldEncounter>? Fought { add { } remove { } }
    public event Action<string, string>? GateRefused { add { } remove { } }
    public event Action<string, string>? GateUnlocked { add { } remove { } }

    public void Beaten(Ungilded.Content.FieldEncounter encounter) => Record($"field beaten {encounter.Id}");

    public bool ShutExitsSpeak { set { } }

    private readonly Queue<string> _triggers;

    public ScriptedFieldStage(IEnumerable<string> triggers)
    {
        _triggers = new Queue<string>(triggers);
        Record("field open");
    }

    public void Hold() { }

    public void HandBack()
    {
        if (_triggers.TryDequeue(out var beat)) Triggered?.Invoke(beat);
        else Left?.Invoke();
    }

    public void StartAt(string start, IReadOnlyCollection<string> played, bool fightAhead) { }

    public void OpenLeave() { }

    public void FrameDialogue(bool waiting = false) { }

    public void ReleaseDialogue() { }

    /// <summary>The scripted field has no packs, no camera and no actors.</summary>
    public Task StepOutAsync(string trigger) => Task.CompletedTask;

    public Task ContactAsync(Ungilded.Content.FieldEncounter fight) => Task.CompletedTask;

    public Task ContactAsync(string trigger) => Task.CompletedTask;

    public void StoryFightWon(string trigger, Ungilded.Content.WaveFightEnd? end) { }

    public Cutscene.IFieldCast? Cast => null;

    public Task SuspendAsync(bool keep = false)
    {
        Record("field suspend");
        return Task.CompletedTask;
    }

    public Task ResumeAsync()
    {
        Record("field resume");
        return Task.CompletedTask;
    }

    public void Close() => Record("field close");

    private void Record(string call)
    {
        Calls.Add(call);
        GD.Print($"[ScriptedFieldStage] {call}");
        Called?.Invoke(call);
    }
}
