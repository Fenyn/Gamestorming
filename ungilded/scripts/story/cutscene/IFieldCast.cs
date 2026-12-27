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

    /// <summary>Play <paramref name="clips"/> on the actor for <paramref name="id"/> one after another, behind those it still plays,
    /// then call <paramref name="then"/>. With <paramref name="stays"/> it keeps the last picture. With <paramref name="leavesOn"/>
    /// they wait until the loop it holds comes to one of those pictures, counted from 0.</summary>
    bool HoldRun(StringName id, StringName[] clips, bool stays, Action then, int[]? leavesOn = null);

    /// <summary>Let <paramref name="clip"/> of the run <paramref name="id"/> still plays end on one of <paramref name="pictures"/>, counted from 0,
    /// and go on with <paramref name="next"/> in place of the clips still to come. False when they play none.</summary>
    bool CutShort(StringName id, StringName clip, int[] pictures, StringName[] next);

    /// <summary>True once everyone has ended the walks and clips of the talk.</summary>
    bool Settled { get; }

    /// <summary>Put the follower at the leader's side, to the right on screen, so neither hides the other.</summary>
    void StandAbreast();

    /// <summary>Walk the hero <paramref name="id"/> to the side of <paramref name="other"/>, on the picture's left or right,
    /// whichever is nearer, to look out toward the viewer there.</summary>
    bool StandBeside(StringName id, StringName other) => false;

    /// <summary>Step the hero <paramref name="id"/> up to <paramref name="other"/>, so that pixel <paramref name="hand"/> of the one meets
    /// pixel <paramref name="at"/> of the other in the picture.</summary>
    bool StepWithinReach(StringName id, StringName other, Vector2I hand, Vector2I at) => false;

    /// <summary>Lay the hero for <paramref name="id"/> on the ground, open his eyes there, or stand him up.</summary>
    bool Lie(StringName id, LyingPose pose);

    /// <summary>Walk the actor for <paramref name="id"/> up to the dead body in the room: <paramref name="offset"/>
    /// is metres along its wall to the viewer's right, and out from the wall.</summary>
    bool ApproachBody(StringName id, Vector2 offset);

    /// <summary>The same up to the symbol on the room's wall, from under its centre.</summary>
    bool ApproachSigil(StringName id, Vector2 offset);

    /// <summary>Walk the hero for <paramref name="id"/> to the place <paramref name="mark"/> of the map, then call
    /// <paramref name="arrived"/>. A hero with no clear floor to it stays, and it is called at once. A figure
    /// of the map goes with <paramref name="walk"/>, whose feet keep their place at <paramref name="walkSpeed"/> metres per second.</summary>
    bool WalkToMark(StringName id, StringName mark, Action arrived, StringName? walk = null, float walkSpeed = 0f);

    /// <summary>Seconds the hero for <paramref name="id"/> still walks in the talk, or 0.</summary>
    float WalkSeconds(StringName id);

    /// <summary>Call <paramref name="then"/> after <paramref name="seconds"/>, if the talk is still on.</summary>
    void PlayAfter(float seconds, Action then);

    /// <summary>Call <paramref name="then"/> when <paramref name="clip"/> of <paramref name="id"/> next comes to one of <paramref name="pictures"/>,
    /// counted from 0, or after <paramref name="atMost"/> seconds.</summary>
    bool WhenPicture(StringName id, StringName clip, int[] pictures, float atMost, Action then) => false;

    /// <summary>Swing the camera to a view of the place <paramref name="mark"/>, or back to the talk when that is empty.</summary>
    bool SwingView(StringName mark, float yaw, float pitch, float metres, double seconds) => false;

    /// <summary>Put <paramref name="id"/> at the place <paramref name="mark"/> at once.</summary>
    bool StandAt(StringName id, StringName mark) => false;

    /// <summary>End every walk, clip and wait of the talk where it is, with nothing that was to follow.</summary>
    void DropActs() { }

    /// <summary>Show or take the thing <paramref name="id"/> of the map until the next story step.</summary>
    bool ShowThing(StringName id, bool shows);

    /// <summary>Fill the grooves of the symbol on the room's wall with white light, up to
    /// <paramref name="share"/> of their height.</summary>
    bool FillSigil(float share, float seconds);

    /// <summary>Shake the camera by up to <paramref name="amplitude"/> metres for <paramref name="seconds"/>.</summary>
    bool Quake(float amplitude, float seconds);

    /// <summary>Show <paramref name="effect"/> once, <paramref name="height"/> metres up at the side of the actor that is toward <paramref name="toward"/>,
    /// or on <paramref name="pixel"/> of its picture.</summary>
    bool Burst(StringName id, StringName toward, PackedScene effect, float height, Color tint, float size, Vector2I? pixel = null) => false;

    /// <summary>Where <paramref name="pixel"/> of the picture of <paramref name="id"/> is on screen, in the viewport's units, or null.</summary>
    Vector2? OnScreen(StringName id, Vector2I pixel) => null;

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
