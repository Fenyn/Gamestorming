using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using PF2e.Data;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>
/// A hero studies a creature, for Recall Knowledge. <see cref="Begin"/> darkens the board and draws the creature's own
/// lines and its journal page from the feet up while the die rolls; <see cref="Resolve"/> plays what came of it. One clock in _Process drives
/// all of it, so <see cref="Finish"/> puts everything back from any moment.
/// </summary>
public partial class KnowledgeStudy : Node
{
    /// <summary>The pale light of a value just learned, on the page and on the target card.</summary>
    public static readonly Color LearnedInk = new(0.9f, 0.98f, 1f);

    [ExportGroup("Scene")]
    [Export] public CanvasLayer BoardLayer { get; set; } = null!;
    [Export] public CanvasLayer SparkLayer { get; set; } = null!;
    [Export] public ColorRect Dark { get; set; } = null!;
    [Export] public StudySprite HeroSprite { get; set; } = null!;
    [Export] public StudySprite CreatureSprite { get; set; } = null!;
    [Export] public StudyMarks Marks { get; set; } = null!;
    [Export] public StudyMarks Sparks { get; set; } = null!;
    [Export] public GhostJournalPage Page { get; set; } = null!;

    [ExportGroup("Fight")]
    [Export] public OrbitCameraRig CameraRig { get; set; } = null!;
    [Export] public HudGeometry Geometry { get; set; } = null!;
    [Export] public HeroFaceStrip HeroFaces { get; set; } = null!;
    [Export] public BoardCardPresenter Cards { get; set; } = null!;

    [ExportGroup("Study")]
    [Export] public float DarkSeconds { get; set; } = 0.45f;
    [Export] public float ClimbSeconds { get; set; } = 1.2f;
    /// <summary>The whole study when no die is shown.</summary>
    [Export] public float BriefSeconds { get; set; } = 0.4f;
    [Export] public float BodyShade { get; set; } = 0.72f;
    [Export] public float StudyLight { get; set; } = 0.6f;
    /// <summary>The light's reach as a share of the body's height, and the least on a 270-line picture.</summary>
    [Export] public Vector2 PoolReach { get; set; } = new(1.2f, 1.1f);
    [Export] public float PoolLeast { get; set; } = 46f;
    /// <summary>The camera frames both units when the HUD or the screen's edge hides more than this share of the creature.</summary>
    [Export] public float MostHidden { get; set; } = 0.12f;
    /// <summary>How far that picture's middle lies from the creature toward the hero, and how wide it opens, as shares of their distance.</summary>
    [Export] public float FrameTowardHero { get; set; } = 0.1f;
    [Export] public float FrameReach { get; set; } = 1.4f;

    [ExportGroup("Colours")]
    [Export] public Color Chalk { get; set; } = new(0.839f, 0.925f, 0.965f);
    [Export] public Color Grey { get; set; } = new(0.588f, 0.627f, 0.675f);
    [Export] public Color Red { get; set; } = new(0.925f, 0.329f, 0.275f);
    [Export] public Color LightCold { get; set; } = new(0.588f, 0.804f, 0.922f);
    /// <summary>The brighter light at the height of a critical success.</summary>
    [Export] public Color LightWhite { get; set; } = new(0.9f, 0.97f, 1f);
    [Export] public Color LightGrey { get; set; } = new(0.431f, 0.471f, 0.549f);
    [Export] public Color LightRed { get; set; } = new(0.863f, 0.235f, 0.196f);
    [Export] public Color PageEdge { get; set; } = new(0.51f, 0.71f, 0.8f);
    [Export] public Color NewInk { get; set; } = LearnedInk;

    [ExportGroup("Sounds")]
    [Export] public Godot.Collections.Array<AudioStreamPlayer> StudySounds { get; set; } = new();
    [Export] public Godot.Collections.Array<AudioStreamPlayer> SuccessSounds { get; set; } = new();
    [Export] public Godot.Collections.Array<AudioStreamPlayer> CriticalSounds { get; set; } = new();
    [Export] public Godot.Collections.Array<AudioStreamPlayer> FailureSounds { get; set; } = new();
    [Export] public Godot.Collections.Array<AudioStreamPlayer> CriticalFailureSounds { get; set; } = new();

    /// <summary>Raised as a study ends, however it ends, before <see cref="Settled"/> completes.</summary>
    public event Action? Ended;

    /// <summary>Stretches every beat, as the combat speed option does.</summary>
    public float Pace { get; set; } = 1f;
    public bool Active { get; private set; }
    public DegreeOfSuccess? Outcome { get; private set; }
    /// <summary>Seconds since the study began, and since its result.</summary>
    public float StudyTime { get; private set; }
    public float OutcomeTime { get; private set; }
    /// <summary>Seconds from the result to the end.</summary>
    public float OutcomeLength { get; private set; }
    public Task Settled => _settled?.Task ?? Task.CompletedTask;

    private TaskCompletionSource? _settled;
    private UnitVisual3D? _hero, _creature;
    private (DegreeOfSuccess Degree, IReadOnlyList<StudyFact> Facts)? _waiting;
    private bool _brief, _framed;
    private float _dark;

    public override void _Ready() => ShowLayers(false);

    public override void _ExitTree() => Finish();

    /// <param name="subject">What the party knew of the creature before this check.</param>
    /// <param name="brief">No die is shown: a short study, then the result.</param>
    public void Begin(UnitVisual3D? hero, UnitVisual3D? creature, StudySubject subject, bool brief)
    {
        Finish();
        (_hero, _creature, _brief) = (hero, creature, brief);
        _settled = new TaskCompletionSource();
        Active = true;
        Outcome = null;
        StudyTime = OutcomeTime = OutcomeLength = _dark = 0;
        Cards.Hold();
        Page.Open(subject);
        Frame();
        if (hero != null && creature != null && creature.Presence is TokenPresence.Shown or TokenPresence.Translucent) hero!.FaceUnit(creature!);
        ShowLayers(true);
        Play(StudySounds);
        Paint(0);
    }

    /// <summary>The result is on the die. A brief study still runs to its end first.</summary>
    public void Resolve(DegreeOfSuccess degree, IReadOnlyList<StudyFact> facts)
    {
        if (!Active || Outcome != null) return;
        if (_brief && StudyTime < BriefSeconds) { _waiting = (degree, facts); return; }
        _waiting = null;
        Outcome = degree;
        OpenOutcome(degree, facts);
        Paint(0);
    }

    /// <summary>End at once and put the board, the units, the card and the camera back.</summary>
    public void Finish()
    {
        if (!Active) return;
        Active = false;
        _waiting = null;
        ShowLayers(false);
        ClearOutcome();
        if (IsInstanceValid(_creature)) _creature!.EndRear();
        _hero = _creature = null;
        if (_framed && IsInstanceValid(CameraRig) && CameraRig.IsInsideTree()) CameraRig.RestorePlanningView();
        _framed = false;
        try { Ended?.Invoke(); }
        finally
        {
            if (IsInstanceValid(Cards)) Cards.Release();
            _settled?.TrySetResult();
        }
    }

    public override void _Process(double delta)
    {
        if (!Active) return;
        if (_hero != null && (!IsInstanceValid(_hero) || !_hero.IsInsideTree())) _hero = null;
        if (_creature != null && (!IsInstanceValid(_creature) || !_creature.IsInsideTree())) _creature = null;
        if (_creature is { Fallen: true } || _hero is { Fallen: true }) { Finish(); return; }
        float step = (float)delta / Mathf.Max(0.01f, Pace);
        StudyTime += step;
        if (Outcome == null && _waiting is { } waiting && StudyTime >= BriefSeconds) Resolve(waiting.Degree, waiting.Facts);
        else if (Outcome != null) OutcomeTime += step;
        if (Outcome != null && OutcomeTime >= OutcomeLength) { Finish(); return; }
        Paint(step);
    }

    /// <summary>The dice panel takes these presses while its die rolls; after that they end the study.</summary>
    public override void _Input(InputEvent input)
    {
        if (!Active || Outcome == null && !_brief) return;
        bool skip = input is InputEventMouseButton { Pressed: true, ButtonIndex: MouseButton.Left or MouseButton.Right }
            || input.IsActionPressed(InputNames.Confirm) || input.IsActionPressed(InputNames.Decline);
        if (!skip) return;
        GetViewport()?.SetInputAsHandled();
        Finish();
    }

    /// <summary>Bring the creature into view when it stands outside the picture or the HUD hides much of it or of its page.</summary>
    private void Frame()
    {
        if (_hero == null || _creature == null || _creature.Presence is not (TokenPresence.Shown or TokenPresence.Translucent)) return;
        CreatureSprite.Follow(_creature, CameraRig.Camera);
        var body = CreatureSprite.Body;
        float hidden = body.Area - body.Intersection(Dark.GetViewportRect()).Area;
        foreach (var panel in Panels()) hidden += panel.Intersection(body).Area;
        if (body.HasArea() && hidden <= body.Area * MostHidden && FitPage()) return;
        var way = _creature.GlobalPosition - _hero.GlobalPosition;
        // The rig centres the middle of two points and stands back with their distance.
        var middle = _creature.GlobalPosition - way * FrameTowardHero + Vector3.Up * _creature.HpBarHeight * 0.5f;
        CameraRig.FrameAction(middle - way * FrameReach * 0.5f, middle + way * FrameReach * 0.5f);
        _framed = true;
    }

    private void ShowLayers(bool shown)
    {
        if (IsInstanceValid(BoardLayer)) BoardLayer.Visible = shown;
        if (IsInstanceValid(SparkLayer)) SparkLayer.Visible = shown;
    }

    private static void Play(IEnumerable<AudioStreamPlayer> sounds)
    {
        foreach (var sound in sounds)
            if (sound.IsInsideTree()) sound.Play();
    }
}
