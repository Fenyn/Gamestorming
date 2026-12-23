namespace Ungilded.Fx;

/// <summary>When an ability's effect plays: on the blow that lands, in turns on several blows, on the user, on the
/// target, on the target turned away from the user, or from the user toward the target. A monster's area can also start at the
/// monster on all sides, land where it is thrown, run along a line, follow each stride it takes, or stay on
/// the square it is laid on.</summary>
public enum AbilityVfxMoment { Hit, Hit2, Self, Target, Reach, Aim, Around, Burst, Line, Trail, Tile }

/// <summary>One line of abilities.txt. Second is the other scene of Hit2, or what those caught show.
/// Ahead is how many squares in front of the user a cone's middle lies, or how far another area was built to reach.</summary>
public sealed record AbilityVfxLook(string Family, string? Second, AbilityVfxMoment Moment, float Ahead);

public static partial class SpellVfxCatalog
{
    public static AbilityVfxLook? AbilityLook(string? actionId)
        => actionId == null ? null : System.Collections.Generic.CollectionExtensions.GetValueOrDefault(AbilityLooks, actionId);

    /// <summary>The look of a blow that can come with more than one kind of damage.</summary>
    public static AbilityVfxLook? BlowLook(string? actionId, PF2e.Data.DamageType? damage)
        => AbilityLook(actionId + "-" + damage?.ToString().ToLowerInvariant()) ?? AbilityLook(actionId);

    /// <summary>Abilities that throw a flask or an egg.</summary>
    public static bool Throws(string? actionId) => actionId is "quick-grenadier" or "graffiti-egg";

    /// <summary>Abilities whose user drinks what comes out of the target.</summary>
    public static bool Drinks(string actionId) => actionId is "suck-blood" or "blood-drain" or "drink-blood";

    public static System.Collections.Generic.IEnumerable<string> AbilityIds => AbilityLooks.Keys;
}
