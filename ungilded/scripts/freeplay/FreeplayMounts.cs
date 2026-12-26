using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using Ungilded.Autoload;
using Ungilded.Data;

namespace Ungilded.Freeplay;

/// <summary>A mount a hero owns in this run. <see cref="Hp"/> is null at full Hit Points.</summary>
public sealed class FreeplayMount
{
    public string Kind { get; set; } = "";
    public int? Hp { get; set; }
}

/// <summary>The mounts a merchant sells, and the enemies that ride into a fight.</summary>
public static class FreeplayMounts
{
    /// <summary>A riding animal by its creature slug, with its price in gold pieces. One not trained for combat panics in a fight.</summary>
    public sealed record Offer(string Kind, int Gold, bool Trained = false);

    public static readonly Offer[] ForSale =
    {
        new("riding-dog", 4), new("riding-pony", 7), new("riding-horse", 8), new("war-pony", 24, Trained: true), new("war-horse", 30, Trained: true),
    };

    public static bool Panics(ICharacter mount)
        => OfferOf(mount) is { Trained: false };

    public static bool IsForSale(ICharacter mount) => OfferOf(mount) != null;

    private static Offer? OfferOf(ICharacter mount)
        => mount.CreatureStats?.SourceDefinition is { } animal ? ForSale.FirstOrDefault(o => o.Kind == CreatureSlug.Normalize(animal.CreatureName)) : null;

    /// <summary>Animals that others ride.</summary>
    private static readonly string[] Ridden =
        { "riding-dog", "riding-pony", "riding-horse", "war-pony", "war-horse", "goblin-dog", "hippogriff", "hippocampus", "pegasus", "skeletal-horse", "dire-wolf", "witchwarg" };

    public static bool IsRidden(EnemyDefinition? animal) => animal != null && Ridden.Contains(CreatureSlug.Normalize(animal.CreatureName));

    /// <summary>Enemies that ride, and what they ride.</summary>
    private static readonly (string Mount, string[] Riders)[] Pairs =
    {
        ("goblin-dog", new[] { "goblin-warrior", "goblin-commando", "goblin-pyro" }),
    };

    /// <summary>How many levels above the enemies of the fight a mount can be.</summary>
    private const int LevelRoom = 2;

    public static EnemyDefinition? Find(DataManager data, string kind)
        => data.Creatures.FirstOrDefault(c => CreatureSlug.Normalize(c.CreatureName) == kind);

    /// <summary>The animals for sale that are large enough to carry <paramref name="hero"/>.</summary>
    public static IEnumerable<(Offer Offer, EnemyDefinition Animal)> For(DataManager data, ICharacter hero)
    {
        foreach (var offer in ForSale)
            if (Find(data, offer.Kind) is { } animal && animal.StatBlock.CreatureSize > MovementRules.SizeOf(hero)) yield return (offer, animal);
    }

    public static ICharacter Create(EnemyDefinition animal, FreeplayMount owned)
    {
        var mount = CreatureFactory.Create(animal, 1);
        if (owned.Hp is { } hp) mount.Health.SetCurrentHP(Math.Clamp(hp, 1, mount.Health.MaxHP));
        return mount;
    }

    /// <summary>The animal <paramref name="rider"/> comes in on, or null when it walks.</summary>
    public static EnemyDefinition? MountFor(DataManager data, EnemyDefinition rider, int level)
    {
        string slug = CreatureSlug.Normalize(rider.CreatureName);
        return Pairs.Where(p => p.Riders.Contains(slug)).Select(p => Find(data, p.Mount))
            .FirstOrDefault(m => m != null && m.StatBlock.CreatureLevel <= level + LevelRoom);
    }

    /// <summary>The phantom mount a graveknight has called before the fight, or null for any other creature.</summary>
    public static ICharacter? Phantom(ICharacter rider)
        => PhantomCall(rider)?.Call(rider).Creature;

    /// <summary>The share of graveknights in Freeplay fights that start on foot and call their phantom mount on their first turn.
    /// At 0 every graveknight rides in.</summary>
    public const float GraveknightsOnFootShare = 0.5f;

    /// <summary>True when <paramref name="rider"/> is a graveknight that walks into this fight. The same fight always gives the same answer.</summary>
    public static bool StartsOnFoot(ICharacter rider, int fightSeed, int place)
    {
        if (PhantomCall(rider) == null || new Random(FreeplayRun.Mix(fightSeed, place, 1)).NextDouble() >= GraveknightsOnFootShare) return false;
        PhantomMountAction.StartOnFoot(rider);
        return true;
    }

    private static PhantomMountAction? PhantomCall(ICharacter rider)
        => rider.Features?.ActiveFeatures.SelectMany(f => f.GrantedActions).OfType<PhantomMountAction>().FirstOrDefault();
}
