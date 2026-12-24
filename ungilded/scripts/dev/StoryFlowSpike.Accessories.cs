using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story;

namespace Ungilded.Dev;

/// <summary>
/// Accessory checks: during the director run the Player carries the book on every line from the body
/// scene's cue on, and no portrait shows an accessory; on a worn portrait the overlay shows the face's
/// frame and flip on every sampled frame.
/// </summary>
public partial class StoryFlowSpike
{
    /// <summary>Seconds the frame check samples a worn portrait while it talks and then rests.</summary>
    [Export] public float AccessorySampleSeconds { get; set; } = 3f;

    private const string BodySceneId = "tutorial_scene4_dead_truthseeker";
    private const string Player = "The Player";
    private const string Friend = "The Friend";
    private const string Book = "book";

    /// <summary>An accessory with portrait art. The story has none now; the overlay check wears it.</summary>
    private const string WornAccessory = "spectacles";

    /// <summary>The book's carrier as each line of a sequence starts.</summary>
    private sealed record Carrier(string Sequence, int Line, AccessoryState Friend, AccessoryState Player);

    /// <summary>The body scene's line, from 1, that wakes the book.</summary>
    private int BookLine => SequenceOf(BodySceneId).Lines.ToList().FindIndex(l => l.AccessoryCues.Count > 0) + 1;

    private static List<Carrier> RecordCarriers(PrologueDirector director, Func<PrologueBeat?> beat)
    {
        var carriers = new List<Carrier>();
        director.Dialogue.LineStarted += line =>
        {
            if (beat()?.Sequence is not { } sequence) return;
            carriers.Add(new Carrier(sequence.Id, sequence.Lines.IndexOf(line) + 1,
                director.Wardrobe.StateOf(Friend, Book), director.Wardrobe.StateOf(Player, Book)));
        };
        return carriers;
    }

    private void CheckCarriers(List<Carrier> carriers)
    {
        int wake = carriers.FindIndex(c => c.Sequence == BodySceneId && c.Line == BookLine);
        Check($"the body scene wakes the book (line {BookLine})", BookLine > 0 && wake > 0);
        if (wake < 0) return;
        Check($"no one carries the book on the {wake} lines before it wakes",
            carriers.Take(wake).All(c => c.Friend == AccessoryState.Hidden && c.Player == AccessoryState.Hidden));
        var later = carriers.Skip(wake).ToList();
        Check($"the Player carries the book on all {later.Count} lines from then on",
            later.All(c => c.Friend == AccessoryState.Hidden && c.Player == AccessoryState.Carried));
    }

    /// <summary>Count the spoken lines whose portrait shows an accessory: the book has no portrait art.</summary>
    private static List<string> RecordWornFaces(PrologueDirector director)
    {
        var worn = new List<string>();
        director.Dialogue.LineStarted += line =>
        {
            if (!line.IsNarration && director.Dialogue.SpeakerPortrait?.OverlayShown == true) worn.Add(line.Text);
        };
        return worn;
    }

    private void CheckWornFaces(List<string> worn) =>
        Check($"no portrait shows an accessory ({worn.Count} do)", worn.Count == 0);

    /// <summary>While the Player wears an accessory, the overlay shows the face's atlas region and flip on every frame.</summary>
    private async Task CheckAccessoryFrames()
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        AddChild(director);
        var box = director.Dialogue;
        director.Wardrobe.Set(Player, WornAccessory, AccessoryState.Worn);

        var play = box.Play(SequenceOf(BodySceneId));
        await NextFrame();
        while (box.CurrentLine != null && box.CurrentLine.Speaker != Player)
        {
            box.Advance();
            if (box.IsRevealing) box.Advance();
            await NextFrame();
        }

        int samples = 0, off = 0;
        var regions = new HashSet<Rect2>();
        for (float waited = 0; waited < AccessorySampleSeconds; waited += (float)GetProcessDeltaTime())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            samples++;
            var view = box.SpeakerPortrait;
            if (view?.Texture is not AtlasTexture face || view.Overlay?.Texture is not AtlasTexture glasses
                || !view.OverlayShown || face.Region != glasses.Region || view.Overlay.FlipH != view.FlipH)
            {
                off++;
                continue;
            }
            regions.Add(face.Region);
        }
        Check($"a worn accessory tracks the face frame ({samples} samples, {off} off, {regions.Count} frames seen)",
            samples > 0 && off == 0 && regions.Count > 1);

        await PlayThrough(box, play);
        director.QueueFree();
        await NextFrame();
    }

    private Task PlayThrough(DialogueBox box, DialogueSequence sequence) => PlayThrough(box, box.Play(sequence));

    private async Task PlayThrough(DialogueBox box, Task play)
    {
        while (!play.IsCompleted)
        {
            box.Advance();
            await NextFrame();
        }
    }
}
