using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using Ungilded.Data;

namespace Ungilded.Story;

/// <summary>
/// Runs the Prologue's <see cref="Beats"/> in order. Narration and black-backdrop dialogue play with
/// the black overlay up. A board-backdrop dialogue prepares the next encounter first and fades the
/// black out over <see cref="BoardRevealSeconds"/>. A set-backdrop dialogue builds its cutscene set
/// behind the black the same way, plays each line's stage cues on it, and frees it after the beat
/// unless the next beat uses the same set. A narration beat with a page that reveals the set builds
/// the next beat's set first, so the page shows it behind the text; when the next beat is a Field
/// beat it builds the field behind an earlier page instead and flies the camera over it
/// (PrologueDirector.Intro.cs). An
/// Encounter beat runs through the <see cref="IEncounterRunner"/> as the black goes over
/// <see cref="FightRevealSeconds"/>, then the black comes back over <see cref="BlackoutSeconds"/> and
/// the runner releases the board. A Defeat prepares and runs the same encounter again. A Field beat
/// opens the walkable field and plays its triggered beats as the party sets off their spots
/// (PrologueDirector.Field.cs); a Field-backdrop sequence outside a field plays over black. After the
/// last beat the director loads <see cref="TitleScenePath"/>.
/// </summary>
public partial class PrologueDirector : Node
{
    [Export] public Array<PrologueBeat> Beats { get; set; } = new();

    /// <summary>A node that implements <see cref="IEncounterRunner"/>. Empty uses <see cref="StubEncounterRunner"/>.</summary>
    [Export] public Node? EncounterRunnerNode { get; set; }

    /// <summary>Scene loaded after the last beat. Empty stays in this scene.</summary>
    [Export(PropertyHint.File, "*.tscn")] public string TitleScenePath { get; set; } = "";

    /// <summary>On: a new Prologue starts in the loft over the tavern. Off: it starts in the sewer with the older first talk, as
    /// before the lower ward was made. A save opens where it was made with either.</summary>
    [Export] public bool StartsInLowerWard { get; set; } = true;

    /// <summary>Start <see cref="RunAsync"/> from _Ready.</summary>
    [Export] public bool AutoStart { get; set; } = true;

    /// <summary>The beat the auto start begins at. The beats before it are fast-forwarded, not played.</summary>
    [Export] public int StartBeat { get; set; }

    /// <summary>Black to board before a board lead-in, to a cutscene set, and back to the field.
    /// A fight's board uses <see cref="FightRevealSeconds"/>.</summary>
    [Export] public float BoardRevealSeconds { get; set; } = 1.5f;

    /// <summary>Board to black, after a fight or before a black-backdrop beat.</summary>
    [Export] public float BlackoutSeconds { get; set; } = 0.5f;

    /// <summary>How long the screen stays black once a beat has ended its field, before the next scene opens.</summary>
    [Export] public float FieldEndBlackSeconds { get; set; } = 0.4f;

    /// <summary>A run that ends on white darkens to black over this before the title loads.</summary>
    [Export] public float EndDarkenSeconds { get; set; } = 2f;

    /// <summary>Fires as beat <c>index</c> starts.</summary>
    public event Action<int, PrologueBeat>? BeatStarted;

    /// <summary>Fires after the last beat, before the title scene loads.</summary>
    public event Action? Finished;

    /// <summary>The encounter side. Set it before <see cref="RunAsync"/> to replace the export.</summary>
    public IEncounterRunner Runner { get; set; } = null!;

    public FadeOverlay Fade { get; private set; } = null!;
    public NarrationScreen Narration { get; private set; } = null!;
    public DialogueBox Dialogue { get; private set; } = null!;
    public TutorialPopup Popup { get; private set; } = null!;
    public Letterbox Letterbox { get; private set; } = null!;

    public PictureView Picture { get; private set; } = null!;

    public bool IsRunning { get; private set; }

    /// <summary>Who carries or wears what for the whole run. The dialogue box reads and changes it; a
    /// live set shows it as the glow on each speaker's actor.</summary>
    public Wardrobe Wardrobe { get; } = new();

    private int _prepared;

    /// <summary>The Player wears his homemade gear while this scene is up, however it ends.</summary>
    public override void _EnterTree() => HeroSpriteMap.BeginPrologueOutfit(this);

    public override void _ExitTree() => HeroSpriteMap.EndPrologueOutfit(this);

    public override void _Ready()
    {
        Fade = GetNode<FadeOverlay>("%Fade");
        Narration = GetNode<NarrationScreen>("%Narration");
        Dialogue = GetNode<DialogueBox>("%Dialogue");
        Popup = GetNode<TutorialPopup>("%Popup");
        Letterbox = GetNode<Letterbox>("%Letterbox");
        Picture = GetNode<PictureView>("%Picture");
        Dialogue.Wardrobe = Wardrobe;
        Dialogue.WardrobeChanged += ShowWardrobe;
        Dialogue.BeforeLine = PlayCues;
        Narration.PageStarted += line => _ = PlayCues(line);

        if (EncounterRunnerNode is IEncounterRunner runner) Runner = runner;
        else
        {
            if (EncounterRunnerNode != null)
                GD.PushError($"[Prologue] {EncounterRunnerNode.Name} does not implement IEncounterRunner.");
            Runner = new StubEncounterRunner();
        }

        WirePartyMenu();
        WireSaveMenu();
        BeatStarted += (_, beat) => ScoreBeat(beat);
        BeatStarted += (_, beat) => _startedBeat = beat;
        if (AutoStart) _ = RunLogged();
    }

    /// <summary>Play every beat from <paramref name="startBeat"/> on, then load the title scene when
    /// one is set. The beats before <paramref name="startBeat"/> are fast-forwarded first. A run from a
    /// <paramref name="save"/> goes on where that was made.</summary>
    public async Task RunAsync(int startBeat = 0, StorySave? save = null)
    {
        if (IsRunning) return;
        IsRunning = true;
        Fade.SetOpaque(true);
        _prepared = 0;
        World = new() { Tutorial = Runner.Scripted };
        startBeat = Math.Clamp(startBeat, 0, Beats.Count);
        _fromWard = save != null ? save.Field.Steps != null : StartSteps != null || StartsInLowerWard && !Runner.Scripted;
        if (save != null) startBeat = Restore(save);
        else
        {
            FastForward(startBeat);
            CountSteps(startBeat);
            if (StartSteps != null) World.CountSteps(StartSteps);
            _place = StartPlace;
        }
        try
        {
            // A start inside a Field beat's triggered run opens that field and plays from there.
            int field = FieldOwning(startBeat);
            for (int i = field >= 0 ? field : startBeat; i < Beats.Count;)
            {
                var beat = Beats[i];
                if (OtherOpening(beat))
                {
                    i = beat.Kind == BeatKind.Field ? FieldRunEnd(i) : i + 1;
                    continue;
                }
                BeatStarted?.Invoke(i, beat);
                if (beat.OutsideWalls && Skips(beat))
                {
                    i++;
                    continue;
                }
                if (beat.Kind == BeatKind.Field)
                {
                    i = await PlayField(i, i == field ? startBeat : i + 1);
                    continue;
                }
                await PlayBeat(i, beat);
                if (beat.UnlocksFreeplay) await EarnFreeplay();
                i++;
            }
            await Fade.Darken(EndDarkenSeconds);
        }
        finally
        {
            FreeSet();
            IsRunning = false;
            _loaded.TrySetResult();
        }
        Finished?.Invoke();
        if (TitleScenePath.Length > 0) GetTree().ChangeSceneToFile(TitleScenePath);
    }

    private async Task RunLogged()
    {
        try { await RunAsync(StartBeat, StorySaves.TakeNext()); }
        catch (Exception e)
        {
            // A scene change frees the director mid-beat; its abandoned awaits may throw on freed nodes.
            if (IsInstanceValid(this) && IsInsideTree()) GD.PushError($"[Prologue] {e}");
        }
    }

    private async Task PlayBeat(int index, PrologueBeat beat)
    {
        switch (beat.Kind)
        {
            case BeatKind.Narration when beat.Sequence != null:
                await Fade.FadeIn(BlackoutSeconds);
                var revealed = beat.Sequence.Lines.Any(l => l.RevealsSet) ? SetAt(index + 1) : null;
                if (revealed != null) await EnsureSet(revealed);
                PlanIntroField(index, beat.Sequence);
                await LoadIntroField();
                var pages = Narration.Play(beat.Sequence, HoldIntroPage);
                // The narration's own black covers the set until a page reveals it. The intro field
                // takes the overlay's black down itself once it is built.
                if (revealed != null) Fade.SetOpaque(false);
                await pages;
                break;
            case BeatKind.Dialogue when beat.Sequence is { } sequence:
                if (sequence.Backdrop == DialogueBackdrop.Board)
                {
                    int next = NextEncounter(index);
                    if (next > 0) await PrepareEncounter(next);
                    await Fade.FadeOut(BoardRevealSeconds);
                }
                else if (sequence is { Backdrop: DialogueBackdrop.Set, CutsceneSet: { } set })
                {
                    await EnsureSet(set, sequence.Lines.FirstOrDefault());
                    await Fade.FadeOut(BoardRevealSeconds);
                }
                else await Fade.FadeIn(BlackoutSeconds);
                await Dialogue.Play(sequence);
                if (_set != null && sequence.EndCues.Count > 0) await _set.PlayEnd(sequence.EndCues);
                break;
            case BeatKind.Card when beat.Card != null:
                await Fade.FadeIn(BlackoutSeconds);
                var card = beat.Card.Instantiate<TitleCard>();
                AddChild(card);
                await card.Play();
                card.QueueFree();
                break;
            case BeatKind.Encounter:
                await PlayEncounter(beat.Encounter);
                break;
            default:
                GD.PushError($"[Prologue] beat {index} ({beat.Kind}) has no sequence.");
                break;
        }
        await LeaveSet(index);
    }

    /// <param name="encounter">The encounter's number.</param>
    /// <param name="goesInto">The score of the scene that goes on from the fight's last picture, with its music. Empty: the screen goes black.</param>
    private async Task PlayEncounter(int encounter, string goesInto = "")
    {
        while (true)
        {
            await PrepareEncounter(encounter);
            var outcome = await RevealAndRun(() => Runner.Run(encounter));
            if (goesInto.Length > 0 && outcome == EncounterOutcome.Victory)
            {
                Ungilded.Audio.SoundBoard.Instance?.CarryFight(goesInto);
                await Fade.HoldStill();
            }
            else await Fade.FadeIn(BlackoutSeconds);
            Runner.Release(encounter);
            _prepared = 0;
            if (outcome == EncounterOutcome.Victory) return;
        }
    }

    /// <summary>Prepare <paramref name="encounter"/> behind the black unless it is already prepared.</summary>
    private async Task PrepareEncounter(int encounter)
    {
        if (_prepared == encounter) return;
        await Fade.FadeIn(BlackoutSeconds);
        FreeSet();
        if (_prepared != 0) Runner.Release(_prepared);
        await Runner.Prepare(encounter);
        _prepared = encounter;
    }

    /// <summary>The encounter of the first Encounter beat after <paramref name="index"/>, or 0.</summary>
    private int NextEncounter(int index)
    {
        for (int i = index + 1; i < Beats.Count; i++)
            if (Beats[i].Kind == BeatKind.Encounter) return Beats[i].Encounter;
        return 0;
    }
}
