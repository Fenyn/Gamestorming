using Godot;

namespace Ungilded.World;

/// <summary>Someone the host leads about the map a frame at a time, in place of a <see cref="Path"/>.</summary>
public partial class WardPerson
{
    /// <summary>The host leads them from now on. The party can walk through them.</summary>
    public void Lead()
    {
        SetSolid(false);
        Actor?.Sprite.SetUnseen(1f);
        var tween = CreateTween();
        if (Actor is { } actor) tween.TweenMethod(Callable.From<float>(actor.Sprite.SetUnseen), 1f, 0f, ShowSeconds);
    }

    /// <summary>Be at a point of their walk, on the way along <paramref name="way"/>.</summary>
    public void LeadOn(Vector3 at, Vector2 way, float speed)
    {
        if (_talking || Actor is not { } actor) return;
        GlobalPosition = OnGround(at);
        if (way != Vector2.Zero) actor.Face(way);
        actor.Sprite.SetPace(true, speed, speed);
        _walking = true;
    }

    /// <summary>Stand at a place, or where they have got to while the clock is stopped.</summary>
    public void LeadStand(Vector3 at, Vector2 facing)
    {
        if (_talking) return;
        GlobalPosition = OnGround(at);
        _home = new Stop(GlobalPosition, facing, "");
        Halt();
        Face(facing);
    }

    /// <summary>Stand where they are while the clock is stopped.</summary>
    public void LeadHalt()
    {
        if (!_talking) Halt();
    }
}
