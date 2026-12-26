using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using Ungilded.Autoload;
using Ungilded.Story;

namespace Ungilded.Dev;

/// <summary>
/// Story layer check. Headless it loads every dialogue sequence and checks empty text, speaker names
/// and narration flags; checks both portrait sets; runs the
/// Prologue director through every beat with <see cref="StubEncounterRunner"/> and
/// <see cref="ScriptedFieldStage"/> and checks the beat order, the field and runner calls and the
/// backdrop behind each line; checks who carries the
/// book on each line; prepares Encounter 2 with the real runner and checks the glow on the
/// hero tokens through the body scene; checks the combat camera turns under the tips and the dialogue box
/// in Encounter 1 (StoryFlowSpike.Camera.cs); and checks the tutorial popup queue.
/// Rendered, it also saves the title, narration, dialogue, token glow and popup captures.
/// </summary>
public partial class StoryFlowSpike : SpikeBase
{
    [Export] public Array<DialogueSequence> Sequences { get; set; } = new();
    [Export] public Array<SpeakerPortraits> Portraits { get; set; } = new();
    [Export] public PackedScene? PrologueScene { get; set; }
    [Export] public PackedScene? TitleScene { get; set; }

    /// <summary>The combat harness, shown behind the board captures.</summary>
    [Export] public PackedScene? BoardScene { get; set; }

    [Export(PropertyHint.Dir)] public string ShotDirectory { get; set; } = "";
    [Export] public Vector2I ShotSize { get; set; } = new(1600, 900);

    /// <summary>Fade length used for the director run, so the spike stays quick.</summary>
    [Export] public float QuickFadeSeconds { get; set; } = 0.05f;

    [Export] public float RunTimeoutSeconds { get; set; } = 60f;

    /// <summary>Seconds the combat harness gets to build and frame its board before a capture.</summary>
    [Export] public float BoardSettleSeconds { get; set; } = 6f;

    private static readonly string[] Speakers = { "The Player", "The Friend" };

    /// <summary>Beat starts, field calls and runner calls in the order of the Prologue's beat list, with
    /// the stub runner in Story mode and the scripted field firing each spot's trigger in list order.</summary>
    private static readonly string[] ExpectedTrace =
    {
        "narration:tutorial_narrative_intro",
        "field:s1_drop_tunnel", "field open",
        "dialogue:tutorial_scene1_sewer_banter:field",
        "dialogue:tutorial_scene2_rat_encounter:field",
        "encounter:1", "field suspend", "prepare 1", "run 1", "release 1", "field resume",
        "encounter:2", "field suspend", "prepare 2", "run 2", "release 2", "field resume",
        "dialogue::field",
        "dialogue:tutorial_scene4_dead_truthseeker:field",
        "dialogue:s6_body:field",
        "dialogue:s6_book:field",
        "dialogue::field",
        "dialogue:s6_dagger:field",
        "dialogue:tutorial_scene7_boss_chamber:field",
        "encounter:4", "field suspend", "prepare 4", "run 4", "release 4", "field resume",
        "dialogue:s9_symbol:field", "field close",
    };

    /// <summary>Record the scripted field's calls into <paramref name="trace"/>.</summary>
    private static void TraceField(PrologueDirector director, List<string> trace) =>
        director.FieldOpened += stage =>
        {
            if (stage is not ScriptedFieldStage scripted) return;
            trace.AddRange(scripted.Calls);
            scripted.Called += trace.Add;
        };

    protected override string Banner => "==================== STORY FLOW SPIKE ====================";

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);
        if (PrologueScene == null || TitleScene == null || BoardScene == null)
        {
            AbortFail("[StoryFlow] a scene export is not assigned.");
            return;
        }

        CheckSequences();
        CheckPortraits();
        CheckSceneLinks();
        await CheckDirectorRun();
        await CheckStartBeats();
        await CheckPagesFit();
        await CheckAccessoryFrames();
        await CheckTokenGlow();
        await CheckPopupQueue();
        if (!Headless) await SaveCaptures();
    }

    private void CheckSequences()
    {
        foreach (var sequence in Sequences)
        {
            var lines = sequence.Lines.ToList();
            Check($"{sequence.Id}: no line has empty text", lines.All(l => l.Text.Trim().Length > 0));
            Check($"{sequence.Id}: speakers are The Player, The Friend or empty",
                lines.All(l => l.Speaker.Length == 0 || Speakers.Contains(l.Speaker)));
            Check($"{sequence.Id}: narration lines and only those have no speaker",
                lines.All(l => l.IsNarration == (l.Speaker.Length == 0)));
            Check($"{sequence.Id}: no Unity italic tags", lines.All(l => !l.Text.Contains("<i>")));
        }
    }

    private void CheckPortraits()
    {
        foreach (var name in Speakers)
        {
            var set = Portraits.FirstOrDefault(p => p.Speaker == name);
            Check($"{name} has a portrait set", set != null);
            if (set == null) continue;
            foreach (var emotion in System.Enum.GetValues<Emotion>())
            {
                var talk = set.TalkingFor(emotion);
                Check($"{name} {emotion}: rests on \"{set.For(emotion)}\", talks with \"{talk}\"",
                    set.Has(set.For(emotion)) && set.Has(talk) && talk != set.For(emotion)
                    && set.Frames!.GetFrameCount(talk) > 1 && set.Frames.GetAnimationLoop(talk));
            }
        }
    }

    /// <summary>The title has no way into the parked Tutorial (this scripted scene), and its Prologue
    /// button opens the same beats with the scripts off; the Prologue returns to the title; the title
    /// is the main scene.</summary>
    private void CheckSceneLinks()
    {
        var title = TitleScene!.Instantiate<TitleScreen>();
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        Check("the title has no Tutorial button", title.FindChild("Story", owned: false) != null && title.FindChild("Tutorial", owned: false) == null);
        Check("the Tutorial's runner plays the scripted fights",
            director.GetChildren().OfType<Tutorial.Encounters.PrologueEncounterRunner>().FirstOrDefault() is { Scripted: true });
        var free = ResourceLoader.Load<PackedScene>(title.PrologueScenePath)?.Instantiate() as PrologueDirector;
        Check($"the title's Prologue button loads {title.PrologueScenePath}: the same beats with the scripts off",
            free != null && free.Beats.Count == director.Beats.Count && free.FieldScene == director.FieldScene
            && free.GetChildren().OfType<Tutorial.Encounters.PrologueEncounterRunner>().FirstOrDefault() is { Scripted: false });
        Check($"the Prologue ends on {director.TitleScenePath}", director.TitleScenePath == TitleScene.ResourcePath);
        Check("the title is the main scene",
            ProjectSettings.GetSetting("application/run/main_scene").AsString() == TitleScene.ResourcePath);
        title.Free();
        director.Free();
        free?.Free();
    }

    private async Task CheckDirectorRun()
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        director.TitleScenePath = "";
        director.BoardRevealSeconds = QuickFadeSeconds;
        director.BlackoutSeconds = QuickFadeSeconds;
        director.FieldScene = null;
        AddChild(director);
        director.Narration.FadeSeconds = QuickFadeSeconds;

        var stub = new StubEncounterRunner();
        director.Runner = stub;
        var trace = new List<string>();
        PrologueBeat? beat = null;
        var linesShown = new System.Collections.Generic.Dictionary<string, int>();
        bool backdropsRight = true;
        director.BeatStarted += (_, b) => { beat = b; trace.Add(b.Describe()); };
        stub.Called += trace.Add;
        TraceField(director, trace);
        director.Narration.PageStarted += _ => Count(linesShown, beat);
        director.Dialogue.LineStarted += _ =>
        {
            Count(linesShown, beat);
            bool board = beat?.Backdrop is DialogueBackdrop.Board or DialogueBackdrop.Set or DialogueBackdrop.Field;
            if (board ? !director.Fade.IsClear : !director.Fade.IsOpaque)
            {
                backdropsRight = false;
                GD.Print($"  backdrop wrong for {beat?.Describe()}");
            }
        };
        RecordWardrobeAtBeats(director);
        var wornFaces = RecordWornFaces(director);
        var carriers = RecordCarriers(director, () => beat);
        bool finished = false;
        director.Finished += () => finished = true;

        var run = director.RunAsync();
        for (float waited = 0; !run.IsCompleted && waited < RunTimeoutSeconds; waited += (float)GetProcessDeltaTime())
        {
            if (director.Dialogue.IsShowing) director.Dialogue.Advance();
            if (director.Narration.IsWaiting) director.Narration.Advance();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }

        Check("the director ran every beat", run.IsCompletedSuccessfully && finished);
        Check($"beat order and runner calls match the spec ({trace.Count} entries)", trace.SequenceEqual(ExpectedTrace));
        if (!trace.SequenceEqual(ExpectedTrace)) GD.Print("  trace: " + string.Join(" | ", trace));
        Check("each line showed over its backdrop (black, or clear over the board, set or field)", backdropsRight);
        foreach (var b in director.Beats.Where(b => b is { Sequence: not null, TutorialOnly: false } && b.Opening != PrologueOpening.LowerWard && b.Kind != BeatKind.Gate))
        {
            linesShown.TryGetValue(b.Sequence!.Id, out int shown);
            int want = b.Sequence.Lines.Count;
            Check($"{b.Sequence.Id}: {shown} of {want} lines shown", shown == want);
        }
        CheckWornFaces(wornFaces);
        CheckCarriers(carriers);
        Check("the screen is black after the last encounter", director.Fade.IsOpaque);
        Check("no story modal is left open", ModalStack.Instance?.Count == 0);
        director.QueueFree();
    }

    /// <summary>Every page of every dialogue-box sequence fits the text area above the caret strip.</summary>
    private async Task CheckPagesFit()
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        AddChild(director);
        var box = director.Dialogue;
        foreach (var sequence in Sequences.Where(s => !IsIntro(s)))
        {
            var clipped = new List<string>();
            int pages = 0, wrongFaces = 0;
            var play = box.Play(sequence);
            while (!play.IsCompleted)
            {
                await NextFrame();
                if (box.IsRevealing)
                {
                    if (!FaceMatches(box, talking: true)) wrongFaces++;
                    box.Advance();
                }
                await NextFrame();
                if (play.IsCompleted) break;
                pages++;
                if (!FaceMatches(box, talking: false)) wrongFaces++;
                if (!box.PageFits)
                    clipped.Add($"{box.PageText[..System.Math.Min(ClipQuoteLength, box.PageText.Length)]}... ({box.PageOverflow} px over)");
                box.Advance();
            }
            Check($"{sequence.Id}: all {pages} pages fit the box", clipped.Count == 0);
            Check($"{sequence.Id}: portraits talk while typing and rest after ({wrongFaces} wrong)", wrongFaces == 0);
            foreach (var page in clipped) GD.Print($"  clipped: {page}");
        }
        director.QueueFree();
        await NextFrame();
    }

    private const int ClipQuoteLength = 40;

    private bool FaceMatches(DialogueBox box, bool talking)
    {
        var line = box.CurrentLine;
        var set = line == null || line.IsNarration ? null : Portraits.FirstOrDefault(p => p.Speaker == line.Speaker);
        if (set == null) return box.PortraitAnimation == "";
        return box.PortraitAnimation == (talking ? set.TalkingFor(line!.Emotion) : set.For(line!.Emotion));
    }

    private static bool IsIntro(DialogueSequence sequence) =>
        sequence.Backdrop == DialogueBackdrop.Black && sequence.Lines.All(l => l.IsNarration) && sequence.Lines.Count > 1;

    private static void Count(System.Collections.Generic.Dictionary<string, int> counts, PrologueBeat? beat)
    {
        string id = beat?.Sequence?.Id ?? "";
        counts[id] = counts.GetValueOrDefault(id) + 1;
    }

    private async Task CheckPopupQueue()
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        AddChild(director);
        var popup = director.Popup;
        string word = popup.Highlight("3 actions");
        Check($"the highlight uses the ember colour ({word})", word.Contains(popup.HighlightColor.ToHtml(false)));

        var first = popup.ShowMessage($"Each turn you have {word}.");
        var second = popup.ShowMessage("Second message.");
        await NextFrame();
        Check("the popup opens and holds a modal", popup.IsShowing && ModalStack.Instance?.Holds(popup) == true);
        popup.Dismiss();
        await NextFrame();
        Check("dismiss completes the first message only", first.IsCompleted && !second.IsCompleted && popup.IsShowing);
        popup.Dismiss();
        await NextFrame();
        Check("the second dismiss closes the popup", second.IsCompleted && !popup.IsShowing);

        var step = popup.OpenStep(new TipRequest("step", "Step tip."));
        await NextFrame();
        Check("a step tip shows without a modal",
            popup.StepShowing && !popup.IsShowing && ModalStack.Instance?.Holds(popup) != true);
        var rule = popup.ShowMessage("Rule over a step.");
        await NextFrame();
        Check("a rule tip covers the step tip and holds a modal", popup.IsShowing && !popup.StepShowing);
        popup.Dismiss();
        await NextFrame();
        Check("the step tip returns after the rule tip", rule.IsCompleted && popup.StepShowing);
        popup.Dismiss();
        await NextFrame();
        Check("dismiss leaves a step tip open", popup.StepShowing);
        step.Dispose();
        await NextFrame();
        Check("disposing the handle closes the step tip",
            !popup.StepShowing && popup.Current == null && popup.Records[^2].Closed);
        director.QueueFree();
        await NextFrame();
    }

    private async Task NextFrame()
    {
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }
}
