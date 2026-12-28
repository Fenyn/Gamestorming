using System.Linq;
using Godot;
using PF2e.Core;

namespace Ungilded.Fx;

/// <summary>What comes out of a creature that has no blood: three colours, dark to bright, and the shape of a speck.</summary>
/// <param name="Speck">The mote shader's shape: 0 round, 2 chip.</param>
public sealed record Flesh(Color Dark, Color Main, Color Bright, int Speck, bool Slime = false, bool Empty = false)
{
    private const int Round = 0, Chip = 2;
    private static readonly Flesh Ghost = new(new(0.08f, 0.2f, 0.26f), new(0.32f, 0.62f, 0.68f), new(0.92f, 1, 1), Round, Empty: true);
    private static readonly Flesh Slimy = new(new(0.1f, 0.18f, 0.04f), new(0.42f, 0.62f, 0.16f), new(0.9f, 1, 0.65f), Round, Slime: true);
    private static readonly Flesh Bone = new(new(0.3f, 0.22f, 0.12f), new(0.85f, 0.75f, 0.5f), new(1, 0.97f, 0.85f), Chip);
    private static readonly Flesh Leaf = new(new(0.12f, 0.2f, 0.04f), new(0.45f, 0.62f, 0.16f), new(0.95f, 1, 0.65f), Chip);
    private static readonly Flesh Rock = new(new(0.26f, 0.24f, 0.24f), new(0.72f, 0.68f, 0.64f), new(1, 0.98f, 0.92f), Chip);
    private static readonly Flesh Steel = new(new(0.16f, 0.24f, 0.4f), new(0.55f, 0.74f, 1), new(1, 1, 1), Chip);
    private static readonly Flesh Ember = new(new(0.3f, 0.05f, 0.02f), new(1, 0.45f, 0.08f), new(1, 0.85f, 0.4f), Round);
    private static readonly Flesh Water = new(new(0.02f, 0.1f, 0.32f), new(0.12f, 0.42f, 0.8f), new(0.7f, 0.93f, 1), Round);
    private static readonly Flesh Ice = new(new(0.03f, 0.14f, 0.42f), new(0.3f, 0.6f, 0.95f), new(0.8f, 0.96f, 1), Chip);
    private static readonly Flesh Earth = new(new(0.26f, 0.18f, 0.12f), new(0.72f, 0.58f, 0.42f), new(1, 0.92f, 0.76f), Chip);
    private static readonly Flesh Air = new(new(0.12f, 0.26f, 0.26f), new(0.42f, 0.7f, 0.66f), new(0.92f, 1, 0.98f), Round);

    // The first trait that fits decides. An element counts only for an elemental, since a fire giant bleeds.
    private static readonly (string Trait, Flesh Flesh)[] Kinds =
    {
        ("incorporeal", Ghost), ("spirit", Ghost), ("ooze", Slimy), ("skeleton", Bone), ("plant", Leaf), ("leshy", Leaf), ("construct", Rock),
    };
    private static readonly (string Trait, Flesh Flesh)[] Elements =
    {
        ("fire", Ember), ("cold", Ice), ("water", Water), ("earth", Earth), ("air", Air), ("metal", Steel), ("wood", Leaf),
    };

    /// <summary>Null for a creature that bleeds.</summary>
    public static Flesh? Of(ICharacter creature)
    {
        if (creature.CreatureStats?.Traits is not { } own) return null;
        if (own.HasTraitById("elemental")) return Elements.FirstOrDefault(kind => own.HasTraitById(kind.Trait)).Flesh ?? Rock;
        return Kinds.FirstOrDefault(kind => own.HasTraitById(kind.Trait)).Flesh;
    }
}
