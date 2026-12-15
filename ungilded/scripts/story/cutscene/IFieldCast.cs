using Godot;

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

    /// <summary>Hop the actor that speaks for <paramref name="speaker"/>.</summary>
    bool Hop(string speaker);
}
