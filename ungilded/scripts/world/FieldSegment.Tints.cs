using Godot;
using Ungilded.Look;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>Draws the party and the people of a map at the sprite tint of the look that lights it (<see cref="LookScene.SpriteTint"/>).
/// They take a look's tint when they are made, and a door leads to a map with another look.</summary>
public partial class FieldSegment
{
    /// <summary>How bright the party is drawn against the people of a map, where the look darkens its sprites.</summary>
    [Export(PropertyHint.Range, "1,1.5,0.01")] public float PartyLift { get; set; } = 1f;

    private Color? _tinted;
    private bool _darkened;

    private void KeepTints()
    {
        var tint = LookScene.ActiveSpriteTint;
        if (tint == _tinted) return;
        _tinted = tint;
        // Where no look has darkened the sprites, they stay as they were made.
        if (tint == Colors.White && !_darkened) return;
        _darkened = true;
        foreach (var person in _people.Values) Tint(person.Actor, 1f);
        float lift = tint == Colors.White ? 1f : PartyLift;
        Tint(Walker?.Actor, lift);
        foreach (var follower in _followers) Tint(follower.Actor, lift);
    }

    private static void Tint(CutsceneActor? actor, float shade)
    {
        if (actor != null && IsInstanceValid(actor)) actor.SetShade(shade);
    }
}
