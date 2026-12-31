using System;
using Godot;
using Ungilded.Combat;
using Ungilded.Story;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>A field as the stage cues of a dialogue line see it: each cue goes to the component that does it.</summary>
public sealed class FieldCast(FieldPeople people, FieldInteractions interactions, FieldActors actors, FieldScenes scenes, FieldFraming framing)
    : IFieldCast
{
    public Vector3? PositionOf(StringName id) => actors.PositionOf(id);

    public bool Face(StringName id, Vector2 facing) => actors.Face(id, facing);

    public bool ShowEmote(StringName id, Emote emote, float hold) => actors.ShowEmote(id, emote, hold);

    public bool Hold(StringName id, StringName pose, bool stays = false) => actors.Hold(id, pose, stays);

    public bool HoldRun(StringName id, StringName[] clips, bool stays, Action then, int[]? leavesOn = null) => actors.HoldRun(id, clips, stays, then, leavesOn);

    public bool CutShort(StringName id, StringName clip, int[] pictures, StringName[] next) => actors.CutShort(id, clip, pictures, next);

    public bool Settled => actors.Settled;

    public void StandAbreast() => actors.StandAbreast();

    public bool StepWithinReach(StringName id, StringName other, Vector2I hand, Vector2I at) => actors.StepWithinReach(id, other, hand, at);

    public bool Lie(StringName id, LyingPose pose) => actors.Lie(id, pose);

    public bool ApproachBody(StringName id, Vector2 offset) => actors.ApproachBody(id, offset);

    public bool ApproachSigil(StringName id, Vector2 offset) => actors.ApproachSigil(id, offset);

    public bool WalkToMark(StringName id, StringName mark, Action arrived, StringName? walk = null, float walkSpeed = 0f) =>
        actors.WalkToMark(id, mark, arrived, walk, walkSpeed);

    public float WalkSeconds(StringName id) => actors.WalkSeconds(id);

    public void PlayAfter(float seconds, Action then) => actors.PlayAfter(seconds, then);

    public bool WhenPicture(StringName id, StringName clip, int[] pictures, float atMost, Action then) => actors.WhenPicture(id, clip, pictures, atMost, then);

    public bool SwingView(StringName mark, float yaw, float pitch, float metres, double seconds) => actors.SwingView(mark, yaw, pitch, metres, seconds);

    public bool StandAt(StringName id, StringName mark) => actors.StandAt(id, mark);

    public void DropActs() => actors.DropActs();

    public bool ShowThing(StringName id, bool shows) => actors.ShowThing(id, shows);

    public bool Voice(string speaker, StringName id) => actors.Voice(speaker, id);

    public bool Hop(string speaker) => actors.Hop(speaker);

    public bool ShowAccessory(string speaker, AccessoryState state) => actors.ShowAccessory(speaker, state);

    public bool TakeProp(StringName id) => interactions.TakeProp(id);

    public bool Leave(StringName id, float seconds) => people.Leave(id, seconds);

    public bool Light(string look, float seconds) => people.Light(look, seconds);

    public bool StandBeside(StringName id, StringName other) => framing.StandBeside(id, other);

    public bool Enter(StringName id, float seconds) => framing.Enter(id, seconds);

    public bool FillSigil(float share, float seconds) => scenes.FillSigil(share, seconds);

    public bool Quake(float amplitude, float seconds) => scenes.Quake(amplitude, seconds);

    public bool Burst(StringName id, StringName toward, PackedScene effect, float height, Color tint, float size, Vector2I? pixel = null) =>
        scenes.Burst(id, toward, effect, height, tint, size, pixel);

    public Vector2? OnScreen(StringName id, Vector2I pixel) => scenes.OnScreen(id, pixel);

    public bool PlayStep(StringName step) => scenes.PlayStep(step);

    public float StepSeconds(StringName step) => scenes.StepSeconds(step);
}
