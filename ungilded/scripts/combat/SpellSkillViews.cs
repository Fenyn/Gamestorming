using System.Collections.Generic;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// How a spell or skill action selects what it affects. Drives which player-turn mode the
/// controller enters after the intent is raised. Pure Ungilded data — no engine types.
/// </summary>
public enum TargetingKind
{
    /// <summary>Single living enemy within range (spell attacks, single-target saves).</summary>
    SingleEnemy,
    /// <summary>Single living ally within range, self included (Heal touch/ranged, Battle Medicine).</summary>
    SingleAlly,
    /// <summary>Choose one or more enemies explicitly, up to MaxTargets.</summary>
    MultiEnemy,
    /// <summary>Choose one or more living allies explicitly, up to MaxTargets.</summary>
    MultiAlly,
    /// <summary>Player aims an origin tile that orients a burst/cone template (Breathe Fire).</summary>
    AreaAim,
    /// <summary>Self-centered emanation — no target selection, cast fires immediately (Heal 3-action).</summary>
    SelfArea,
    /// <summary>Choose a creature on either side, subject to the spell's targeting rules.</summary>
    SingleAny,
    /// <summary>Choose up to MaxTargets creatures on either side (Forbidding Ward: an ally and an enemy).</summary>
    MultiAny,
    /// <summary>Pick <see cref="TargetingPlan.SquareCount"/> contiguous squares in range one at a time, then cast (Grease).</summary>
    SquaresAim,
}

/// <summary>
/// UI-facing snapshot of one castable spell (or one cost-variant of a variable-cost spell).
/// Deliberately carries no PF2e engine types so passive Control scripts can render it.
/// </summary>
public sealed record SpellEntryView
{
    public string SignatureName { get; init; } = "";
    public int SignaturePriority { get; init; }
    public required string SpellId { get; init; }
    /// <summary>Index into the spell's CostVariants, or -1 for a fixed-cost spell.</summary>
    public int VariantIndex { get; init; } = -1;
    public required string Name { get; init; }
    /// <summary>True for a cantrip (unlimited casts), false for a slot spell.</summary>
    public bool IsCantrip { get; init; }
    public bool IsFocus { get; init; }
    /// <summary>The spell's rank, for the menu's rank rows.</summary>
    public int Rank { get; init; }
    /// <summary>The spell's name without its cost variant.</summary>
    public string SpellName { get; init; } = "";
    /// <summary>The spell's detail card with no cost variant chosen.</summary>
    public Ungilded.Data.ActionDetail? SpellCard { get; init; }
    /// <summary>Actions this entry costs, as a number. <see cref="CostText"/> is the same value drawn.</summary>
    public int ActionCost { get; init; }
    public string CostText { get; init; } = "";
    public string SlotsText { get; init; } = "";
    public TargetingKind Targeting { get; init; }
    public bool Castable { get; init; }
    /// <summary>One-line rules text for the chip tooltip, straight from the spell data. Empty when
    /// the source has none — never invented by the UI.</summary>
    public string Description { get; init; } = "";
    /// <summary>Why the chip is greyed out ("Needs 2 actions (1 left)", "No spell slots left"),
    /// derived in the executor from the exact gate that failed. Empty when castable, or when the
    /// cause isn't determinable — the tooltip then adds nothing.</summary>
    public string UnavailableReason { get; init; } = "";

    /// <summary>The hover card: rows and rulebook text at the rank the cast would take effect at.</summary>
    public Ungilded.Data.ActionDetail? Card { get; init; }

    /// <summary>The slot ranks a spontaneous cast may spend, lowest first. Empty for cantrips, focus
    /// spells and prepared casts. The command menu offers a choice when it holds two or more.</summary>
    public IReadOnlyList<SlotRankView> SlotRanks { get; init; } = System.Array.Empty<SlotRankView>();
}

/// <summary>One spell slot rank a spontaneous cast can spend: the slot, the rank the spell takes effect
/// at from it (lower than the slot when the spell is not heightened), and the slots of that rank left.</summary>
public sealed record SlotRankView(int SlotRank, int EffectiveRank, int SlotsLeft);

/// <summary>UI-facing snapshot of one castable skill action (Trip / Demoralize / Battle Medicine).</summary>
public sealed record SkillEntryView
{
    public bool IsCharacterAbility { get; init; }
    /// <summary>The command sub-menu that lists this entry.</summary>
    public ActionMenuGroup Group { get; init; } = ActionMenuGroup.Skills;
    /// <summary>True when the entry also gets a row on the command menu itself.</summary>
    public bool Pinned { get; init; }
    public int SignaturePriority { get; init; }
    public string BadgeText { get; init; } = "";
    public required string ActionId { get; init; }
    public required string Name { get; init; }
    /// <summary>Always false — a skill action is never a cantrip. Present so the chip row can read
    /// one shape for spell and skill entries alike.</summary>
    public bool IsCantrip { get; init; }
    /// <summary>Actions this entry costs, as a number. <see cref="CostText"/> is the same value drawn.</summary>
    public int ActionCost { get; init; }
    public string CostText { get; init; } = "1";
    public TargetingKind Targeting { get; init; }
    public bool Castable { get; init; }
    /// <summary>One-line rules text for the chip tooltip, straight from the action data. Empty when
    /// the source has none — never invented by the UI.</summary>
    public string Description { get; init; } = "";
    /// <summary>Why the chip is greyed out ("No adjacent foe", "Needs 2 actions (1 left)"), derived
    /// in the executor from the exact gate that failed. Empty when castable, or when the cause
    /// isn't determinable — the tooltip then adds nothing.</summary>
    public string UnavailableReason { get; init; } = "";
    /// <summary>True when pressing the entry lists its options instead of using it.</summary>
    public bool HasOptions { get; init; }
    /// <summary>The entry this one is an option of, or empty.</summary>
    public string OptionOf { get; init; } = "";
    /// <summary>The spell an option stands for, or empty; it gives the row its icon.</summary>
    public string SpellId { get; init; } = "";
    public Ungilded.Data.ActionDetail? Card { get; init; }
}

/// <summary>
/// Result of resolving a spell/skill's legal target set: the interaction kind plus the tiles the
/// player may click. For <see cref="TargetingKind.SelfArea"/> the tile set is empty (cast at once).
/// </summary>
public sealed class TargetingPlan
{
    public TargetingKind Kind { get; init; }
    public int MaxTargets { get; init; } = 1;
    /// <summary><see cref="TargetingKind.SquaresAim"/> only: how many contiguous squares the cast takes.</summary>
    public int SquareCount { get; init; }
    public HashSet<PF2eVec> Tiles { get; init; } = new();

    /// <summary>The creatures it may target; empty when it aims at squares.</summary>
    public HashSet<PF2e.Core.ICharacter> Creatures { get; } = new();

    internal void Add(PF2e.Core.ICharacter creature)
    {
        Creatures.Add(creature);
        Tiles.UnionWith(CreatureTargetTiles.For(creature));
    }
}
