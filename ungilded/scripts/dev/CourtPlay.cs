using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Story;
using Ungilded.Story.Cutscene;

namespace Ungilded.Dev;

/// <summary>
/// Play the end of the Prologue from the court on (F6 on <c>scenes/dev/court_play.tscn</c>). After "--" on the
/// command line, <c>from=c2_tavern</c> starts at another scene, <c>shots=folder</c> advances the lines by itself
/// and saves the view of each one there, then quits, <c>still=0.1</c> sets the seconds between
/// pictures of the staging, <c>speed=3</c> the time scale, <c>slow=17</c> the line
/// that goes back to normal speed with ten pictures a second, <c>skip</c> presses Enter in the opening camera move of a
/// painting, <c>track=file</c> writes down ten times a second where everybody is, with clip, facing and pieces
/// (<c>tools/art/story_sets/continuity.py</c> reads it), <c>line=5</c> sets how long each line stays, <c>plainbox</c> puts the painting's lines in the normal box, and <c>only</c> stops after the first scene.
/// </summary>
public partial class CourtPlay : Node
{
    [Export] public PackedScene? PrologueScene { get; set; }

    /// <summary>The sequence the run starts at.</summary>
    [Export] public string StartSequence { get; set; } = "c1_court";

    /// <summary>With shots=: seconds each line stays after it has started.</summary>
    [Export] public float LineSeconds { get; set; } = 2.6f;

    /// <summary>With shots=: seconds between pictures while the box is closed.</summary>
    [Export] public float StagingSeconds { get; set; } = 0.7f;

    private PrologueDirector _director = null!;
    private string _shots = "";
    private string _scene = "";
    private int _line, _still, _slowFrom;

    public override void _ExitTree() => Engine.TimeScale = 1;

    public override void _Ready()
    {
        if (PrologueScene == null)
        {
            GD.PushError("[CourtPlay] PrologueScene is not assigned.");
            return;
        }
        string from = Argument("from", StartSequence);
        _shots = Argument("shots", "");
        Engine.TimeScale = Argument("speed", "1").ToFloat();
        _slowFrom = Argument("slow", "0").ToInt();
        StagingSeconds = Argument("still", $"{StagingSeconds}").ToFloat();
        _director = PrologueScene.Instantiate<PrologueDirector>();
        _director.AutoStart = false;
        if (_shots.Length > 0)
        {
            _director.TitleScenePath = "";
            // Earned already, so no notice stops the pictures.
            Unlocks.FilePath = "user://court_play_unlocks.json";
            Unlocks.EarnFreeplay();
        }
        AddChild(_director);
        int start = _director.Beats.ToList().FindIndex(b => b.Sequence?.Id == from);
        if (start < 0)
        {
            GD.PushError($"[CourtPlay] no beat plays '{from}'.");
            return;
        }
        if (OS.GetCmdlineUserArgs().Contains("only")) _director.Beats = _director.Beats.Slice(0, start + 1);
        _director.BeatStarted += (_, beat) => (_scene, _line, _still) = (beat.Sequence?.Id ?? "title_card", 0, 0);
        _ = Run(start);
        LineSeconds = Argument("line", $"{LineSeconds}").ToFloat();
        if (_shots.Length > 0) _ = Watch();
        if (Argument("track", "") is { Length: > 0 } track) _ = Track(track);
    }

    private static string Argument(string name, string otherwise) =>
        OS.GetCmdlineUserArgs().Where(a => a.StartsWith(name + "=")).Select(a => a[(name.Length + 1)..]).FirstOrDefault(otherwise);

    private async Task Run(int start)
    {
        try
        {
            if (_director.Beats[start] is { Picture: { } picture } beat) await PlayPicture(picture, beat);
            else await _director.RunAsync(start);
        }
        catch (Exception e)
        {
            if (IsInstanceValid(this) && IsInsideTree()) GD.PushError($"[CourtPlay] {e}");
        }
        if (_shots.Length > 0) GetTree().Quit();
    }

    /// <summary>A painting and its lines without the walk that leads to it.</summary>
    private async Task PlayPicture(PackedScene picture, PrologueBeat beat)
    {
        var lines = beat.Sequence!;
        _scene = lines.Id;
        if (OS.GetCmdlineUserArgs().Contains("plainbox")) lines.TextPlace = null;
        _director.Picture.Open(picture);
        _director.Fade.SetOpaque(false);
        await _director.TalkOverPicture(lines);
        await _director.PlayOverPicture(beat);
    }

    private async Task Watch()
    {
        DialogueLine? shown = null;
        while (IsInsideTree())
        {
            var line = _director.Dialogue.CurrentLine;
            if (line == null || line == shown)
            {
                await Wait(StagingSeconds);
                if (_still == 3 && _director.Picture.Visible && OS.GetCmdlineUserArgs().Contains("skip"))
                    Input.ParseInputEvent(new InputEventKey { Keycode = Key.Enter, Pressed = true });
                if (_director.Fade.IsOpaque && _scene != "title_card") continue;
                Save($"{_scene}_l{_line:00}_s{_still++:00}");
                continue;
            }
            shown = line;
            _line++;
            _still = 0;
            if (_line == _slowFrom) (Engine.TimeScale, StagingSeconds) = (1, 0.1f);
            await Wait(LineSeconds);
            Save($"{_scene}_l{_line:00}");
            while (_director.Dialogue.CurrentLine == line && (_director.Dialogue.IsRevealing || _director.Dialogue.ShowsAdvanceMark))
            {
                _director.Dialogue.Advance();
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            }
        }
    }

    /// <summary>One row for each person in view and each piece: scene, line, seconds, name, x, z, clip or turn, facing. A person's row
    /// goes on with who speaks and the body's place on the screen: left, top, right, bottom and metres from the camera.</summary>
    private async Task Track(string file)
    {
        using var rows = FileAccess.Open(file, FileAccess.ModeFlags.Write);
        double seconds = 0, next = 0;
        while (IsInsideTree())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            if (!IsInsideTree()) return;
            seconds += GetProcessDeltaTime();
            if (seconds < next || GetTree().Root.FindChild("Pieces", true, false) is not { } pieces) continue;
            next = seconds + 0.1;
            string now = $"{_scene}\t{_line}\t{seconds:0.00}";
            foreach (var actor in pieces.GetParent().GetNode("%Actors").GetChildren().OfType<CutsceneActor>().Where(a => a.Visible))
                rows.StoreLine($"{now}\t{actor.Name}\t{actor.Position.X:0.000}\t{actor.Position.Z:0.000}\t{actor.Sprite.DrawnClip}\t{actor.Facing.X:0.#},{actor.Facing.Y:0.#}\t{(_director.Dialogue.IsRevealing || _director.Dialogue.ShowsAdvanceMark ? _director.Dialogue.CurrentLine?.Speaker ?? "-" : "-")}\t{OnScreen(actor)}");
            foreach (var piece in pieces.GetChildren().OfType<Node3D>())
                rows.StoreLine($"{now}\t*{piece.Name}\t{piece.Position.X:0.000}\t{piece.Position.Z:0.000}\t{(piece.Visible ? "shown" : "hidden")}\t{piece.RotationDegrees.Y:0}");
            rows.Flush();
        }
    }

    private string OnScreen(CutsceneActor actor)
    {
        if (GetViewport().GetCamera3D() is not { } camera) return "";
        const float halfBody = 0.2f;
        var side = camera.GlobalBasis.X * halfBody;
        var foot = camera.UnprojectPosition(actor.GlobalPosition - side);
        var head = camera.UnprojectPosition(actor.GlobalPosition + side + Vector3.Up * actor.Sprite.BodyHeight);
        return $"{foot.X:0},{head.Y:0},{head.X:0},{foot.Y:0},{-camera.ToLocal(actor.GlobalPosition).Z:0.00}";
    }

    private async Task Wait(float seconds) => await ToSignal(GetTree().CreateTimer(seconds), SceneTreeTimer.SignalName.Timeout);

    private void Save(string name)
    {
        using var shown = ScreenPicture.Take(GetViewport());
        shown.SaveJpg($"{_shots}/{name}.jpg", 0.94f);
    }
}
