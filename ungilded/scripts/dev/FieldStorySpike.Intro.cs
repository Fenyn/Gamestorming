using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Settings;
using Ungilded.Story;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// The intro's hand-off into the field (design/onboarding/sewer_polish.md, H), from beat 0 on the real
/// field. The field is built once, behind the narration; the page that reveals it shows the live field
/// behind its text with no black, while the camera flies the director's
/// <see cref="PrologueDirector.IntroFlyby"/> in its authored time and lands on the follow pose at the
/// start screen's yaw as the page fades out; the Field beat starts on the same field, and the party is
/// held until the camera lands. A second run advances the revealing page early and checks the camera
/// lands within the path's settle time. A third starts at the Field beat as the F9 menu does and checks
/// the field opens with no narration and no flight, with the camera where the intro lands it. A fourth
/// drops the field scene after the run starts and checks the intro builds nothing. Rendered, the first run saves <c>intro_flyby_sheet.png</c> (frames at even times from the end of
/// the scenery crossfade to the landing), <c>intro_flyby_start.png</c> and <c>intro_flyby_land.png</c>.
/// UNGILDED_FIELD_STORY=intro runs only these checks.
/// </summary>
public partial class FieldStorySpike
{
    [Export] public int SheetFrames { get; set; } = 8;

    [Export] public int SheetColumns { get; set; } = 4;

    /// <summary>Size of one frame on the sheet, pixels.</summary>
    [Export] public Vector2I SheetCell { get; set; } = new(456, 256);

    [Export] public int SheetLabelHeight { get; set; } = 28;

    [Export] public int SheetGap { get; set; } = 8;

    /// <summary>Seconds into the revealing page the second run advances it.</summary>
    [Export] public float EarlyAdvanceSeconds { get; set; } = 2.5f;

    /// <summary>Seconds a measured flight, settle or page fade may differ from its authored time: a
    /// frame or two, and the stall of a capture.</summary>
    [Export] public float FlightToleranceSeconds { get; set; } = 0.25f;

    /// <summary>Longest wait for one intro run, from the first page to the party being free.</summary>
    [Export] public float IntroTimeoutSeconds { get; set; } = 90f;

    private const float PoseToleranceMetres = 0.05f;
    private const float PoseToleranceDegrees = 0.5f;

    private static bool IntroOnly => OS.GetEnvironment("UNGILDED_FIELD_STORY") == "intro";

    /// <summary>What one intro run saw. Times are seconds since the revealing page started.</summary>
    private sealed class IntroTrace
    {
        public FieldSegment? Field;
        public ScreenScene? Room;
        public Vector4 LitAtReveal;
        public int Segments;
        public bool FadeRose, BlackBehind, FreeWhileFlying;
        public double? AdvancedAt, LandedAt, ClosedAt, FreeAt;
        public bool? TextInBar;
        public bool OtherPackInFlight;
        public string OtherRoomSeen = "";
        public HashSet<int>? InView;
        public int FloorMoved;

        /// <summary>Seconds the last page's own picture takes to fade once the page is gone.</summary>
        public double PictureFade;
        public readonly List<(double Clock, float Yaw, float Height)> Flight = new();
    }

    /// <summary>Luminance (0 to 255) under which a flyby pixel counts as void, and the most of a frame
    /// that may be void.</summary>
    [Export] public float VoidLuminance { get; set; } = 10f;
    [Export] public float MaxVoidShare { get; set; } = 0.32f;

    /// <summary>Least turn, degrees, and drop, metres, of the spiral down onto the party.</summary>
    private const float SpiralTurnDegrees = 45f, SpiralDropMetres = 8f;

    /// <summary>The spiral runs from this many keys before the end to the landing.</summary>
    [Export] public int SpiralKeys { get; set; } = 1;

    private async Task CheckIntro()
    {
        var landed = await CheckIntroRun(early: false);
        await CheckIntroRun(early: true);
        await CheckFieldJump(landed);
        await CheckIntroWithoutField();
    }

    /// <summary>A host that drops the field scene after the run starts, as prologue_run does: the intro
    /// builds no field and flies nothing, the revealing page shows over black, and the Field beat opens
    /// the scripted field.</summary>
    private async Task CheckIntroWithoutField()
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        director.TitleScenePath = "";
        director.BoardRevealSeconds = QuickFadeSeconds;
        director.BlackoutSeconds = QuickFadeSeconds;
        int segments = 0;
        void CountSegments(Node node)
        {
            if (node is FieldSegment) segments++;
        }
        GetTree().NodeAdded += CountSegments;
        AddChild(director);
        director.Narration.FadeSeconds = QuickFadeSeconds;
        DialogueLine? page = null;
        director.Narration.PageStarted += line => page = line;
        _ = director.RunAsync();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        director.FieldScene = null;
        bool revealed = false, overBlack = true;
        for (float waited = 0; waited < IntroTimeoutSeconds && director.LiveField == null; waited += (float)GetProcessDeltaTime())
        {
            if (page is { RevealsSet: true } && director.Narration.IsShowing)
            {
                revealed = true;
                overBlack &= director.Fade.IsOpaque;
            }
            if (director.Narration.IsWaiting) director.Narration.Advance();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        GetTree().NodeAdded -= CountSegments;
        Check($"field scene dropped after the start: no field is built ({segments}), the revealing page shows over black, and the Field beat opens the scripted field",
            segments == 0 && revealed && overBlack && director.LiveField is ScriptedFieldStage);
        director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>Play the intro from beat 0 to the party being free. Returns the camera's transform
    /// once the Field beat has started.</summary>
    private async Task<Transform3D?> CheckIntroRun(bool early)
    {
        string tag = early ? "intro, advanced early" : "intro";
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        director.TitleScenePath = "";
        var trace = new IntroTrace();
        void CountSegments(Node node)
        {
            if (node is FieldSegment) trace.Segments++;
        }
        GetTree().NodeAdded += CountSegments;
        AddChild(director);
        var path = director.IntroFlyby;
        Check($"{tag}: the Prologue has an intro flight ({path?.Keys.Count ?? 0} keys, {path?.Seconds ?? 0:0.0} s)",
            path is { Keys.Count: > 0 });
        if (path == null)
        {
            GetTree().NodeAdded -= CountSegments;
            director.QueueFree();
            return null;
        }

        DialogueLine? page = null;
        director.Narration.PageStarted += line => page = line;
        _ = director.RunAsync();
        bool capture = !early && !Headless;
        var frames = new List<(double Seconds, Image Frame, Image Picture)>();
        double clock = 0, firstFrame = director.Narration.SceneryFadeSeconds;
        for (float waited = 0; waited < IntroTimeoutSeconds && trace.FreeAt == null; waited += (float)GetProcessDeltaTime())
        {
            if (page is not { RevealsSet: true })
            {
                if (director.Narration.IsWaiting) director.Narration.Advance();
            }
            else
            {
                if (trace.Field == null) StartTrace(director, trace);
                else clock += GetProcessDeltaTime();
                trace.PictureFade = page.Scenery == null ? 0 : director.Narration.SceneryFadeSeconds;
                WatchIntro(director, trace, clock);
                if (trace.TextInBar == null && clock >= director.Narration.FadeSeconds && director.Narration.IsShowing)
                    trace.TextInBar = director.Narration.BottomBarRect.Encloses(director.Narration.PageRect);
                if (early && trace.AdvancedAt == null && clock >= EarlyAdvanceSeconds && director.Narration.IsWaiting)
                {
                    director.Narration.Advance();
                    trace.AdvancedAt = clock;
                }
                if (capture && trace.Field != null && frames.Count < SheetFrames)
                {
                    double next = firstFrame + frames.Count * (path.Seconds - firstFrame) / Math.Max(1, SheetFrames - 1);
                    bool last = frames.Count == SheetFrames - 1;
                    if (last ? trace.LandedAt != null : clock >= next)
                    {
                        var frame = Grab();
                        frames.Add((clock, frame, PictureOf(director.Narration, frame)));
                    }
                }
            }
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        GetTree().NodeAdded -= CountSegments;

        Transform3D? pose = null;
        if (trace.Field is { } field && IsInstanceValid(field))
        {
            CheckIntroTrace(tag, director, path, trace, early);
            await WaitSeconds(field.Rooms.RoomFadeSeconds);
            CheckLitRoom($"{tag}: after the landing", field);
            var shown = field.Roamers.Packs.Where(p => p.Visible).Select(p => p.ScreenId).Distinct().ToList();
            Check($"{tag}: no other room's story pack shows in flight ({!trace.OtherPackInFlight}) or after the landing ({string.Join(", ", shown)} of {field.Roamers.Packs.Count} pack creatures' rooms)",
                field.Roamers.Packs.Count > 0 && !trace.OtherPackInFlight && shown.All(s => s == field.Floor.ActiveScreen)
                && field.Roamers.Packs.Where(p => p.ScreenId == field.Floor.ActiveScreen).All(p => p.Visible));
            pose = field.Camera.Camera.GlobalTransform;
            if (capture)
            {
                if (frames.Count > 0) SaveImage(frames[0].Frame, ShotDirectory, "intro_flyby_start.png");
                SaveViewportCapture(ShotDirectory.PathJoin("intro_flyby_land.png"));
                await SaveSheet(frames.Select(f => ($"{f.Seconds:0.0} s", f.Frame)).ToList(), ShotDirectory,
                    "intro_flyby_sheet.png", SheetColumns, SheetCell, SheetLabelHeight, SheetGap);
                var voids = frames.Select(f => (f.Seconds, Share: ShareBelow(f.Picture, VoidLuminance))).ToList();
                Check($"{tag}: every flyby frame shows architecture, no more than {MaxVoidShare:0.00} near-black ({string.Join(", ", voids.Select(v => $"{v.Seconds:0.0} s {v.Share:0.00}"))})",
                    voids.Count > 0 && voids.All(v => v.Share <= MaxVoidShare));
            }
        }
        else Check($"{tag}: the intro builds the field behind the narration", false);
        director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        return pose;
    }

    /// <summary>The part of <paramref name="frame"/> between the narration's bars, or all of it once
    /// the narration is gone.</summary>
    private Image PictureOf(NarrationScreen narration, Image frame)
    {
        if (!narration.IsShowing) return frame;
        float scale = frame.GetHeight() / GetViewport().GetVisibleRect().Size.Y;
        var picture = narration.PictureRect;
        return frame.GetRegion(new Rect2I(0, Mathf.CeilToInt(picture.Position.Y * scale), frame.GetWidth(),
            Mathf.FloorToInt(picture.Size.Y * scale)));
    }

    private static void StartTrace(PrologueDirector director, IntroTrace trace)
    {
        trace.Field = director.IntroField;
        if (trace.Field == null) return;
        trace.Room = trace.Field.Floor.Screens.GetValueOrDefault(trace.Field.StartScreen);
        trace.LitAtReveal = trace.Field.Rooms.LitRect;
    }

    private static void WatchIntro(PrologueDirector director, IntroTrace trace, double clock)
    {
        if (trace.Field is not { } field || !IsInstanceValid(field)) return;
        trace.FadeRose |= !director.Fade.IsClear;
        trace.BlackBehind |= director.Narration.IsShowing && !director.Narration.ShowsSet;
        bool free = field.Party.Walker is { Frozen: false };
        if (field.Camera.Flying && free) trace.FreeWhileFlying = true;
        if (field.Camera.Flying && field.Camera.FlybySeconds > 0)
        {
            trace.Flight.Add((field.Camera.FlybyClock, field.Camera.Yaw, field.Camera.Camera.GlobalPosition.Y));
            trace.OtherPackInFlight |= field.Roamers.Packs.Any(p => p.Visible && p.ScreenId != field.StartScreen);
            if (trace.OtherRoomSeen == "") trace.OtherRoomSeen = RoomInView(field);
            // Up to here the last page's picture still covers the field.
            if (clock >= director.Narration.SceneryFadeSeconds) WatchFloor(field, trace);
        }
        if (trace.LandedAt == null && !field.Camera.Flying)
        {
            trace.LandedAt = clock;
            WatchFloor(field, trace);
        }
        if (trace.ClosedAt == null && !director.Narration.IsShowing) trace.ClosedAt = clock;
        if (trace.FreeAt == null && free && director.LiveField is FieldStage) trace.FreeAt = clock;
    }

    private void CheckIntroTrace(string tag, PrologueDirector director, FlybyPath path, IntroTrace trace, bool early)
    {
        var field = trace.Field!;
        var rig = field.Camera;
        double landed = trace.LandedAt ?? double.NaN, closed = trace.ClosedAt ?? double.NaN, free = trace.FreeAt ?? double.NaN;
        Check($"{tag}: the field is built once, before the revealing page ({trace.Segments} built)",
            trace.Segments == 1 && trace.Room != null);
        var startRoom = field.Floor.RoomRects[field.StartScreen];
        Check($"{tag}: only {field.StartScreen} is lit as the flight starts ({trace.LitAtReveal})",
            trace.LitAtReveal.IsEqualApprox(new Vector4(startRoom.Position.X, startRoom.Position.Y, startRoom.End.X, startRoom.End.Y)));
        Check($"{tag}: no floor comes into view or goes in flight ({trace.FloorMoved} tiles changed, {trace.InView?.Count ?? 0} in view)",
            trace.FloorMoved == 0 && trace.InView is { Count: > 0 });
        Check($"{tag}: the camera never points at another room's floor{(trace.OtherRoomSeen == "" ? "" : $" ({trace.OtherRoomSeen})")}",
            trace.OtherRoomSeen == "");
        Check($"{tag}: the revealing page shows the live field, and no black comes up until the party is free",
            !trace.FadeRose && !trace.BlackBehind);
        if (early)
        {
            double settle = landed - (trace.AdvancedAt ?? double.NaN);
            Check($"{tag}: the camera lands {settle:0.00} s after the advance (settle {path.SettleSeconds:0.00} s)",
                Math.Abs(settle - path.SettleSeconds) <= FlightToleranceSeconds);
        }
        else
        {
            Check($"{tag}: the camera flies the path in {landed:0.00} s (authored {path.Seconds:0.00} s)",
                Math.Abs(landed - path.Seconds) <= FlightToleranceSeconds);
            CheckSpiral(tag, path, trace);
        }
        Check($"{tag}: the revealing page's text sits inside the lower bar", trace.TextInBar == true);
        Check($"{tag}: the bars are off the screen once the page is gone", director.Narration.BarReveal == 0f);
        Check($"{tag}: the page is gone as the camera lands and its picture {trace.PictureFade:0.0} s later (gone at {closed:0.00} s, landed at {landed:0.00} s)",
            Math.Abs(closed - landed - trace.PictureFade) <= FlightToleranceSeconds);
        Check($"{tag}: the party is held while the camera flies, and free as the picture is gone ({free - landed:0.00} s after it lands)",
            !trace.FreeWhileFlying && free - landed - trace.PictureFade <= FlightToleranceSeconds);
        Check($"{tag}: the Field beat starts on the same field and rooms, with no rebuild",
            director.LiveField is FieldStage { Segment: var live } && live == field
            && field.Floor.Screens.GetValueOrDefault(field.StartScreen) == trace.Room);

        float startYaw = field.Floor.Plan.Screens[field.StartScreen].StartYaw;
        float distance = ViewPreferences.TryGetCameraDistance(CameraZoomSlot.Exploration, out float stored)
            ? stored : rig.FollowDistance;
        distance = Mathf.Clamp(distance, rig.ZoomMin, rig.ZoomMax);
        Check($"{tag}: the camera lands on the follow pose (yaw {rig.Yaw:0.0} for {startYaw:0}, pitch {rig.Pitch:0.0}, distance {rig.Distance:0.0})",
            rig.Following && !rig.Flying && SameYaw(rig.Yaw, startYaw)
            && Mathf.Abs(rig.Pitch - rig.FollowPitchDegrees) < PoseToleranceDegrees
            && Mathf.Abs(rig.Distance - distance) < PoseToleranceMetres
            && rig.GlobalPosition.DistanceTo(rig.FollowPoint) < PoseToleranceMetres);
    }

    /// <summary>Count the floor tiles that came into view or went since the last frame. The walls over them follow the camera.</summary>
    private static void WatchFloor(FieldSegment field, IntroTrace trace)
    {
        if (field.Stage.Cutaway is not { Map: { } map } cutaway) return;
        var shown = Enumerable.Range(0, map.Width * map.Height).Where(i => cutaway.InView(i % map.Width, i / map.Width)).ToHashSet();
        if (trace.InView != null) trace.FloorMoved += shown.Count(i => !trace.InView.Contains(i)) + trace.InView.Count(i => !shown.Contains(i));
        trace.InView = shown;
    }

    /// <summary>The first room other than the start screen's with an open floor tile inside the camera's
    /// frame, or nothing.</summary>
    private static string RoomInView(FieldSegment field)
    {
        var camera = field.Camera.Camera;
        foreach (var (id, def) in field.Floor.Plan.Screens)
        {
            if (id == field.StartScreen) continue;
            for (int y = 0; y < def.Layout.Height; y++)
                for (int x = 0; x < def.Layout.Width; x++)
                {
                    var tile = new PF2eVec(x, y);
                    if (field.Floor.Plan.IsFloor(field.Floor.Plan.Global(id, tile)) && camera.IsPositionInFrustum(field.Floor.TileCentre(id, tile)))
                        return $"{id} tile {x},{y} at yaw {field.Camera.Yaw:0}, pitch {field.Camera.Pitch:0}, {field.Camera.FlybyClock:0.0} s";
                }
        }
        return "";
    }

    /// <summary>From the <see cref="SpiralKeys"/>-th key from the end to the landing the camera turns
    /// one way round and only comes down: a spiral onto the party, not a turn then a drop.</summary>
    private void CheckSpiral(string tag, FlybyPath path, IntroTrace trace)
    {
        double lastKey = path.Seconds - path.LandSeconds - path.Keys.Skip(1).TakeLast(SpiralKeys - 1).Sum(k => k.Seconds);
        var leg = trace.Flight.Where(s => s.Clock >= lastKey).ToList();
        if (leg.Count < 2)
        {
            Check($"{tag}: the last leg was sampled ({leg.Count} frames)", false);
            return;
        }
        float turn = Mathf.Wrap(leg[^1].Yaw - leg[0].Yaw, -180f, 180f);
        float drop = leg[0].Height - leg[^1].Height;
        var steps = leg.Zip(leg.Skip(1)).ToList();
        bool oneWay = steps.All(p => Mathf.Wrap(p.Second.Yaw - p.First.Yaw, -180f, 180f) * Mathf.Sign(turn) >= -0.01f);
        bool down = steps.All(p => p.Second.Height <= p.First.Height + 0.01f);
        Check($"{tag}: the last {SpiralKeys} legs spiral down onto the party: {Mathf.Abs(turn):0} degrees of turn over {drop:0.0} m of drop, one way round ({oneWay}) and always down ({down})",
            Mathf.Abs(turn) >= SpiralTurnDegrees && drop >= SpiralDropMetres && oneWay && down);
    }

    /// <summary>The lit rect is the start screen's room alone.</summary>
    private void CheckLitRoom(string tag, FieldSegment field)
    {
        var lit = field.Rooms.LitRect;
        bool onRoom = field.Floor.RoomRects.TryGetValue(field.StartScreen, out var rect)
            && lit.IsEqualApprox(new Vector4(rect.Position.X, rect.Position.Y, rect.End.X, rect.End.Y));
        Check($"{tag} only {field.StartScreen} is lit ({lit})", onRoom && field.Floor.ActiveScreen == field.StartScreen);
    }

    /// <summary>A start at the Field beat, as the F9 menu makes one: the director starts itself there
    /// as it enters the tree. The field opens with no narration and no flight, and the camera stands
    /// where the intro landed it.</summary>
    private async Task CheckFieldJump(Transform3D? landed)
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        int fieldBeat = SewerStart.FieldBeat(director);
        director.StartBeat = fieldBeat;
        director.TitleScenePath = "";
        if (Headless)
        {
            director.BoardRevealSeconds = QuickFadeSeconds;
            director.BlackoutSeconds = QuickFadeSeconds;
        }
        int segments = 0;
        void CountSegments(Node node)
        {
            if (node is FieldSegment) segments++;
        }
        GetTree().NodeAdded += CountSegments;
        AddChild(director);
        bool paged = false;
        director.Narration.PageStarted += _ => paged = true;
        bool flew = false;
        for (float waited = 0; waited < IntroTimeoutSeconds
            && !(director.LiveField is FieldStage { Segment.Party.Walker.Frozen: false } && director.Fade.IsClear); waited += (float)GetProcessDeltaTime())
        {
            flew |= director.LiveField is FieldStage { Segment.Camera.Flying: true };
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        GetTree().NodeAdded -= CountSegments;

        string tag = $"F9 start at the Field beat (beat {fieldBeat})";
        if (director.LiveField is not FieldStage { Segment: var field } || field.Party.Walker is not { Frozen: false })
        {
            Check($"{tag}: the field opens with the party free", false);
            director.QueueFree();
            return;
        }
        Check($"{tag}: the field opens once with the party free, with no narration and no flight ({segments} built)",
            segments == 1 && !paged && !flew && !field.Camera.Flying && director.IntroField == null);
        var camera = field.Camera.Camera.GlobalTransform;
        float metres = landed is { } at ? at.Origin.DistanceTo(camera.Origin) : float.NaN;
        float degrees = landed is { } turn
            ? Mathf.RadToDeg(turn.Basis.GetRotationQuaternion().AngleTo(camera.Basis.GetRotationQuaternion()))
            : float.NaN;
        Check($"{tag}: the camera stands where the intro lands it ({metres:0.000} m, {degrees:0.00} degrees apart)",
            metres < PoseToleranceMetres && degrees < PoseToleranceDegrees);
        CheckLitRoom($"{tag}:", field);
        director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    private static bool SameYaw(float a, float b) => Mathf.Abs(Mathf.Wrap(a - b, -180f, 180f)) < PoseToleranceDegrees;
}
