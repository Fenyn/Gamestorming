using Godot;
using PF2e.Core;

namespace Ungilded.Fx;

/// <summary>What a wound leaves behind. Bone, stone and wood chip, an ooze drips slime, and a ghost leaves nothing.</summary>
public static class MarkFlesh
{
    // The marks take the light of the scene, and the colours are those of specks that shine.
    private const float Lit = 0.62f, LitDark = 0.55f;
    private static readonly Color Hole = new(0.05f, 0.045f, 0.04f);

    /// <summary>The look as this creature takes it. A look that sheds no blood stays as it is.</summary>
    public static ThreeMarkLook On(ThreeMarkLook look, ICharacter creature)
    {
        if (!look.Bleeds || Flesh.Of(creature) is not { } flesh) return look;
        var other = (ThreeMarkLook)look.Duplicate();
        if (look.Body == BodyMarkKind.Runs || flesh.Empty) other.Body = BodyMarkKind.None;
        if (flesh.Empty) other.Ground = GroundMarkKind.None;
        Color dark = Dim(flesh.Dark, LitDark), pale = Dim(flesh.Main, Lit);
        (other.BodyDark, other.BodyPale) = (flesh.Slime ? dark : Hole, pale);
        (other.GroundDark, other.GroundPale) = (dark, pale);
        if (flesh.Slime && other.Ground != GroundMarkKind.None) other.Ground = GroundMarkKind.Drips;
        return other;
    }

    private static Color Dim(Color colour, float by) => new(colour.R * by, colour.G * by, colour.B * by);
}
