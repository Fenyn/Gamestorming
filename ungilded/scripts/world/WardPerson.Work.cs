using Godot;

namespace Ungilded.World;

/// <summary>The way into a clip and out of it: art that has a clip "tend_in" plays it from standing into "tend", and backwards when they stop to talk.</summary>
public partial class WardPerson
{
    private const string WayIn = "_in";

    private void TakeUp(StringName clip)
    {
        if (Actor?.Sprite is not { } sprite || sprite.HeldPose == clip || WayInto(clip) is not { } way)
        {
            Rest(clip);
            return;
        }
        sprite.HoldPose(way, stays: true);
        After(way, clip);
    }

    private void LeaveWork()
    {
        if (Actor?.Sprite is not { } sprite) return;
        if (sprite.HeldPose != IdleClip || WayInto(IdleClip) is not { } way)
        {
            sprite.HeldPose = "";
            return;
        }
        sprite.RewindPose(way);
        After(way, "");
    }

    private StringName? WayInto(StringName clip)
    {
        StringName way = clip + WayIn;
        return !clip.IsEmpty && Actor!.Sprite.PicturesIn(way) > 0 ? way : null;
    }

    /// <summary>Once <paramref name="way"/> has played, <paramref name="clip"/>, unless something else has begun.</summary>
    private void After(StringName way, StringName clip)
    {
        var sprite = Actor!.Sprite;
        GetTree().CreateTimer(sprite.ClipSeconds(way)).Timeout += () =>
        {
            if (IsInstanceValid(sprite) && sprite.HeldPose == way) sprite.HoldPose(clip, stays: false);
        };
    }
}
