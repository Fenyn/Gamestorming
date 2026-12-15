using System;
using System.Linq;
using Godot;
using Ungilded.Story;

namespace Ungilded.Dev;

/// <summary>
/// Play the field with its fights (F6 on <c>scenes/dev/field_play.tscn</c>): instances the Prologue
/// and starts it at the first beat after Encounter <see cref="AfterEncounter"/>, so the field opens
/// where that beat's lines play with the roamers of that floor alive; 0 starts at the Field beat, on
/// the street ladder. The field scene on its own has no host, so a roamer touched there only logs.
/// </summary>
public partial class FieldPlay : Node
{
    [Export] public PackedScene? PrologueScene { get; set; }

    /// <summary>The encounter whose next beat the run starts at; 0 for the Field beat itself.</summary>
    [Export(PropertyHint.Range, "0,4,1")] public int AfterEncounter { get; set; } = 3;

    public override void _Ready()
    {
        if (PrologueScene == null)
        {
            GD.PushError("[FieldPlay] PrologueScene is not assigned.");
            return;
        }
        var director = PrologueScene.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        AddChild(director);
        var beats = director.Beats.ToList();
        int start = AfterEncounter == 0
            ? beats.FindIndex(b => b.Kind == BeatKind.Field)
            : beats.FindIndex(b => b.Kind == BeatKind.Encounter && b.Encounter == AfterEncounter) + 1;
        if (start <= 0 || start >= beats.Count)
        {
            GD.PushError($"[FieldPlay] no beat to start at after Encounter {AfterEncounter}.");
            return;
        }
        GD.Print($"[FieldPlay] starting at beat {start} ({beats[start].Describe()}).");
        _ = Run(director, start);
    }

    private static async System.Threading.Tasks.Task Run(PrologueDirector director, int start)
    {
        try { await director.RunAsync(start); }
        catch (Exception e)
        {
            if (GodotObject.IsInstanceValid(director) && director.IsInsideTree()) GD.PushError($"[FieldPlay] {e}");
        }
    }
}
