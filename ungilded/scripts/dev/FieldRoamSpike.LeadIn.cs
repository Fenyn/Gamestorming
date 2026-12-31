using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// The cut from the field into the roamer fight, timed (sewer review round 3, item 1). From the
/// contact: the white flash peaks at <see cref="FieldFraming.ContactFlashAlpha"/> and is gone after
/// <see cref="FieldFraming.ContactFlashSeconds"/>; the camera pushes <see cref="FieldFraming.ContactPushShare"/>
/// of the way in over <see cref="FieldFraming.ContactPushSeconds"/>, slow at first; the battle cut's
/// blur and vignette reach their ends with the push; the black is up
/// <see cref="Story.PrologueDirector.LeadInBlackSeconds"/> later. The fight's run starts while the
/// black is still up, and the black is gone <see cref="Story.PrologueDirector.FightRevealSeconds"/>
/// after. Rendered, it saves frames at <see cref="LeadInSheetSeconds"/> after the contact as one sheet.
/// </summary>
public partial class FieldRoamSpike
{
    [Export] public string LeadInSheetFile { get; set; } = "r4_leadin_sheet.png";
    [Export] public float[] LeadInSheetSeconds { get; set; } = { 0f, 0.1f, 0.2f, 0.3f };
    [Export] public Vector2I LeadInSheetCell { get; set; } = new(456, 256);

    /// <summary>Seconds a measured lead-in time may differ from its authored time: a frame or two.</summary>
    [Export] public float LeadInToleranceSeconds { get; set; } = 0.06f;

    private sealed class LeadInWatch
    {
        public readonly List<(float At, float Flash, float Cut, float Blur, float Radius, float Dolly)> Samples = new();
        public float? OpaqueAt;
        public readonly List<(string Label, Image Frame)> Frames = new();
        public Image? Before;
        public bool RunUnderBlack;
        public float? RevealSeconds;
    }

    private readonly LeadInWatch _leadIn = new();

    /// <summary>Sample the cut every frame from the contact until the black is up.</summary>
    private void StartLeadInWatch(FieldSegment field)
    {
        var watch = _leadIn;
        float clock = 0f;
        if (!Headless) watch.Before = Grab();
        bool first = true;
        void Sample()
        {
            if (!first) clock += (float)GetProcessDeltaTime();
            first = false;
            // The black comes up, then the cut clears and the field parks in the same frame.
            if (IsInstanceValid(field) && _director.Fade.IsOpaque) watch.OpaqueAt = clock;
            if (!IsInstanceValid(field) || field.Suspended || watch.OpaqueAt != null)
            {
                GetTree().ProcessFrame -= Sample;
                return;
            }
            var cut = field.Framing.ContactCut;
            watch.Samples.Add((clock, cut.Flash, cut.Cut, cut.Blur, cut.VignetteRadius, field.Camera.Dolly));
            if (!Headless && watch.Frames.Count < LeadInSheetSeconds.Length && clock >= LeadInSheetSeconds[watch.Frames.Count])
                watch.Frames.Add(($"{clock:0.00} s", Grab()));
        }
        GetTree().ProcessFrame += Sample;
    }

    /// <summary>As the fight's run starts: note whether the black is still up, then time it going.</summary>
    private async Task WatchFightReveal()
    {
        var fade = _director.Fade;
        _leadIn.RunUnderBlack = !fade.IsClear;
        float waited = 0f;
        while (!fade.IsClear && waited < WaitTimeoutSeconds)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            waited += (float)GetProcessDeltaTime();
        }
        _leadIn.RevealSeconds = waited;
    }

    private async Task CheckLeadIn(FieldSegment field)
    {
        var watch = _leadIn;
        var samples = watch.Samples;
        if (samples.Count == 0)
        {
            Check("lead-in: the contact was sampled", false);
            return;
        }
        // A rendered run grabs a frame for the sheet on the way, and the stalls stretch the clock:
        // it checks the values, and the headless run checks the times.
        bool timed = Headless;
        string untimed = timed ? "" : " (times checked headless)";
        float tol = LeadInToleranceSeconds;
        float flashPeak = samples.Max(s => s.Flash);
        float flashGone = samples.FirstOrDefault(s => s.Flash <= 0f).At;
        Check($"lead-in: the flash peaks at {flashPeak:0.000} (authored {field.Framing.ContactFlashAlpha:0.00}) and is gone {flashGone:0.00} s after the contact (authored {field.Framing.ContactFlashSeconds:0.00} s){untimed}",
            flashPeak <= field.Framing.ContactFlashAlpha + 0.001f && samples.Any(s => s.Flash <= 0f)
            && (!timed || flashPeak > field.Framing.ContactFlashAlpha * 0.5f && flashGone <= field.Framing.ContactFlashSeconds + tol));

        float push = field.Framing.ContactPushSeconds, share = field.Framing.ContactPushShare;
        float endDolly = samples.Min(s => s.Dolly);
        var half = samples.FirstOrDefault(s => s.At >= push / 2f);
        float halfShare = share > 0f ? (1f - half.Dolly) / share : 0f;
        float pushedAt = samples.FirstOrDefault(s => s.Dolly <= 1f - share + 0.001f).At;
        Check($"lead-in: the camera pushes {1f - endDolly:0.00} of the way in by {pushedAt:0.00} s (authored {share:0.00} over {push:0.00} s), {halfShare:0.00} of it at half time (sine in){untimed}",
            Mathf.Abs(1f - endDolly - share) <= 0.01f && (!timed || Mathf.Abs(pushedAt - push) <= tol && halfShare <= 0.4f));

        var cut = field.Framing.ContactCut;
        var last = samples[^1];
        float cutAt = samples.FirstOrDefault(s => s.Cut >= 0.999f).At;
        Check($"lead-in: the blur reaches {last.Blur:0.000} and the vignette {last.Radius:0.00} at {cutAt:0.00} s (authored {cut.BlurStrength:0.00}, {cut.VignetteFrom:0.00} to {cut.VignetteTo:0.00}, feather {cut.VignetteFeather:0.00}){untimed}",
            Mathf.Abs(last.Blur - cut.BlurStrength) <= 0.001f && Mathf.Abs(last.Radius - cut.VignetteTo) <= 0.001f
            && samples[0].Radius > cut.VignetteTo && (!timed || Mathf.Abs(cutAt - push) <= tol));

        float black = _director.LeadInBlackSeconds;
        Check($"lead-in: the black is up {watch.OpaqueAt:0.00} s after the contact (push {push:0.00} s and black {black:0.00} s){untimed}",
            watch.OpaqueAt is { } opaque && (!timed || Mathf.Abs(opaque - push - black) <= tol * 2f));
        Check($"fight reveal: the run starts under the black ({watch.RunUnderBlack}) and the board shows {watch.RevealSeconds:0.00} s later (authored {_director.FightRevealSeconds:0.00} s){untimed}",
            watch.RunUnderBlack && watch.RevealSeconds is { } reveal && (!timed || Mathf.Abs(reveal - _director.FightRevealSeconds) <= tol * 2f));
        if (watch.Before is { } before && watch.Frames.Count > 0)
        {
            float darkBefore = DarkLevel(before), darkFlash = DarkLevel(watch.Frames[0].Frame);
            Check($"lead-in: the flash keeps black black (5th percentile luminance {darkBefore:0} before the contact, {darkFlash:0} in its first frame)",
                darkFlash <= darkBefore + 3f);
        }
        if (!Headless && watch.Frames.Count > 0)
            await SaveSheet(watch.Frames, ShotDirectory, LeadInSheetFile, watch.Frames.Count, LeadInSheetCell);
    }
}
