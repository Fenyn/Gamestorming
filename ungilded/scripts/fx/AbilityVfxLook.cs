namespace Ungilded.Fx;

/// <summary>When an ability's effect plays: on the blow that lands, in turns on several blows, on the user, on the
/// target, on the target turned away from the user, or from the user toward the target. A monster's area can also start at the
/// monster on all sides, land where it is thrown, run along a line, follow each stride it takes, stay on
/// the square it is laid on, fill the space of a swarm, or start where its own Stride ends.</summary>
public enum AbilityVfxMoment { Hit, Hit2, Self, Target, Reach, Aim, Around, Burst, Line, Trail, Tile, Space, Arrive }

/// <summary>One line of abilities.txt. Second is the other scene of Hit2, or what those caught show.
/// Ahead is how many squares in front of the user a cone's middle lies, or how far another area was built to reach.
/// Bolt is what a thrown area flies as.</summary>
public sealed record AbilityVfxLook(string Family, string? Second, AbilityVfxMoment Moment, float Ahead, string Bolt = "acid")
{
    /// <summary>For a Hit: when its user shows Second, as the ability starts or on each stride before the blow.</summary>
    public AbilityVfxMoment? Opening { get; init; }
    public float OpeningAhead { get; init; }
    /// <summary>For a Hit: what crosses to the target before the blow.</summary>
    public string? Flies { get; init; }

    /// <summary>What shows on the user of a Hit before the blow, as a look of its own.</summary>
    public AbilityVfxLook? Before => Opening is { } moment && Second != null ? new(Second, null, moment, OpeningAhead) : null;
}

public static partial class SpellVfxCatalog
{
    public static AbilityVfxLook? AbilityLook(string? actionId)
        => actionId == null ? null : System.Collections.Generic.CollectionExtensions.GetValueOrDefault(AbilityLooks, actionId);

    /// <summary>Creatures that share an ability can each have their own look for it, listed as creature:ability.</summary>
    public static AbilityVfxLook? AbilityLook(string? actionId, PF2e.Core.ICharacter? by)
        => AbilityLook(Ungilded.Data.CreatureSlug.Normalize(by?.CreatureStats?.SourceDefinition?.CreatureName) + ":" + actionId) ?? AbilityLook(actionId);

    /// <summary>The look of a blow that can come from more than one Strike, listed as ability@strike, or with more than one kind of damage.</summary>
    public static AbilityVfxLook? BlowLook(string? actionId, PF2e.Data.DamageType? damage, PF2e.Core.ICharacter? by = null, string? strike = null)
        => StrikeLook(actionId, by, strike) ?? AbilityLook(actionId + "-" + damage?.ToString().ToLowerInvariant()) ?? AbilityLook(actionId, by);

    /// <summary>The look of one Strike of an ability. The ability "strike" stands for a Strike on its own. A row that ends in a kind
    /// of damage is for hits that add that kind.</summary>
    public static AbilityVfxLook? StrikeLook(string? actionId, PF2e.Core.ICharacter? by, string? strike, PF2e.Data.DamageType? added = null)
    {
        if (string.IsNullOrEmpty(strike)) return null;
        string row = actionId + "@" + strike.ToLowerInvariant().Replace(' ', '-');
        return (added is { } kind ? AbilityLook(row + "-" + kind.ToString().ToLowerInvariant(), by) : null) ?? AbilityLook(row, by);
    }

    /// <summary>An ordinary hit with this kind of damage. Bleeding has no critical look.</summary>
    public static AbilityVfxLook? HitLook(PF2e.Data.DamageType? damage, bool crit)
    {
        string row = "hit-" + (damage ?? PF2e.Data.DamageType.Bludgeoning).ToString().ToLowerInvariant();
        return (crit ? AbilityLook(row + "-critical") : null) ?? AbilityLook(row) ?? AbilityLook("hit-bludgeoning");
    }

    /// <summary>The hero's attack on a tongue or strand that holds someone.</summary>
    public const string CutFree = "cut-free";

    /// <summary>Abilities that throw a flask or an egg.</summary>
    public static bool Throws(string? actionId) => actionId is "quick-grenadier" or "graffiti-egg";

    /// <summary>Its bomb can hold a sickness that deals no damage, so it shows where it lands.</summary>
    public const string SicknessBomb = "generate-bomb";

    /// <summary>Abilities whose user drinks what comes out of the target.</summary>
    public static bool Drinks(string actionId) => actionId is "suck-blood" or "blood-drain" or "drink-blood" or "blood-feast";

    /// <summary>For the range: a creature's plain Strikes show the look of an ability whose conditions are hard to meet.</summary>
    internal static void LendLook(string creature, string strike, string ability) => AbilityLooks[creature + ":strike@" + strike] = (AbilityLook(creature + ":" + ability) ?? AbilityLook(ability))!;

    public static System.Collections.Generic.IEnumerable<string> AbilityIds => AbilityLooks.Keys;
}
