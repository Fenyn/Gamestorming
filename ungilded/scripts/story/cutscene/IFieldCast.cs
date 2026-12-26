using System;
using Godot;
using Ungilded.Combat;

namespace Ungilded.Story.Cutscene;

/// <summary>
/// The actors of the walkable field as a dialogue line's stage cues see them: the party and the story
/// pack standing in for a cutscene set's actor ids. Each call returns false when no field actor
/// plays the id, so the cue is skipped.
/// </summary>
public interface IFieldCast
{
    /// <summary>Where the actor for <paramref name="id"/> stands, or null.</summary>
    Vector3? PositionOf(StringName id);

    /// <summary>Turn the actor for <paramref name="id"/> to <paramref name="facing"/> (x along world X,
    /// y along world Z).</summary>
    bool Face(StringName id, Vector2 facing);

    bool ShowEmote(StringName id, Emote emote, float hold);

    /// <summary>Take the item <paramref name="id"/> lying by a body on the field away.</summary>
    bool TakeProp(StringName id);

    /// <summary>Stand the actor for <paramref name="id"/> in its <paramref name="pose"/> clips, or as
    /// usual when that is empty. With <paramref name="stays"/> a clip that does not loop keeps its last frame.</summary>
    bool Hold(StringName id, StringName pose, bool stays = false);

    /// <summary>Put the follower at the leader's side, to the right on screen, so neither hides the other.</summary>
    void StandAbreast();

    /// <summary>Lay the hero for <paramref name="id"/> on the ground, open his eyes there, or stand him up.</summary>
    bool Lie(StringName id, LyingPose pose);

    /// <summary>Walk the actor for <paramref name="id"/> up to the dead body in the room: <paramref name="offset"/>
    /// is metres along its wall to the viewer's right, and out from the wall.</summary>
    bool ApproachBody(StringName id, Vector2 offset);

    /// <summary>The same up to the symbol on the room's wall, from under its centre.</summary>
    bool ApproachSigil(StringName id, Vector2 offset);

    /// <summary>Walk the hero for <paramref name="id"/> to the place <paramref name="mark"/> of the map, then call
    /// <paramref name="arrived"/>. A hero with no clear floor to it stays, and it is called at once.</summary>
    bool WalkToMark(StringName id, StringName mark, Action arrived);

    /// <summary>Seconds the hero for <paramref name="id"/> still walks in the talk, or 0.</summary>
    float WalkSeconds(StringName id);

    /// <summary>Call <paramref name="then"/> after <paramref name="seconds"/>, if the talk is still on.</summary>
    void PlayAfter(float seconds, Action then);

    /// <summary>Show or take the thing <paramref name="id"/> of the map until the next story step.</summary>
    bool ShowThing(StringName id, bool shows);

    /// <summary>Fill the grooves of the symbol on the room's wall with white light, up to
    /// <paramref name="share"/> of their height.</summary>
    bool FillSigil(float share, float seconds);

    /// <summary>Shake the camera by up to <paramref name="amplitude"/> metres for <paramref name="seconds"/>.</summary>
    bool Quake(float amplitude, float seconds);

    /// <summary>Bring the figures the map keeps for <paramref name="id"/> in, to be in place after <paramref name="seconds"/>.</summary>
    bool Enter(StringName id, float seconds);

    /// <summary>Fade the figures the map keeps for <paramref name="id"/> out for good.</summary>
    bool Leave(StringName id, float seconds);

    /// <summary>Move the field's light to the stage's look <paramref name="look"/>.</summary>
    bool Light(string look, float seconds);

    /// <summary>Play the step <paramref name="step"/> of the scene the map acts out.</summary>
    bool PlayStep(StringName step);

    /// <summary>Seconds that step sets for itself, or 0.</summary>
    float StepSeconds(StringName step);

    /// <summary>Let <paramref name="id"/> speak the lines of <paramref name="speaker"/> from now on.</summary>
    bool Voice(string speaker, StringName id);

    /// <summary>Hop the actor that speaks for <paramref name="speaker"/>.</summary>
    bool Hop(string speaker);

    /// <summary>Light or put out the accessory glow on the actor that speaks for <paramref name="speaker"/>.</summary>
    bool ShowAccessory(string speaker, AccessoryState state);
}
