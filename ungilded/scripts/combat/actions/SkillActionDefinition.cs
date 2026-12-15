using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>How the player turn resolves a skill chip once its target is picked.</summary>
internal enum SkillExecutionMode
{
    /// <summary>No target: the chip fires at once (Parry, Reload).</summary>
    Self,
    /// <summary>Pick a creature tile; the generic skill executor resolves it.</summary>
    Tile,
    /// <summary>Pick a destination tile; the definition's <see cref="SkillActionDefinition.MoveTo"/>
    /// resolves it (Shielded Stride, Tap into Blood's Step).</summary>
    MoveTile,
    /// <summary>Pick a foe tile; the charge executor repositions then strikes (Sudden Charge).</summary>
    ChargeTile,
}

/// <summary>
/// Everything the player turn must know about one skill / maneuver / feat action chip: its engine
/// action, its targeting rule, its gating text and how it resolves.
/// </summary>
internal sealed record SkillActionDefinition
{
    /// <summary>Chip id used by the action bar and the controller ("trip", "sudden-charge").</summary>
    internal required string Id { get; init; }

    /// <summary>
    /// True when a feature must grant this action before its chip is available.
    /// </summary>
    internal bool GrantedOnly { get; init; }

    /// <summary>Menu label when the engine name is shared with another chip ("Seek"). Null uses the action's name.</summary>
    internal string? DisplayName { get; init; }
    internal Type? LegacyActionType { get; init; }
    internal bool OpeningStrike { get; init; }
    internal int SignaturePriority { get; init; }

    /// <summary>
    /// A situational basic action (Stand, Escape): listed only while this holds, and then placed
    /// first on the signature row so it is one click away. Null lists the chip always.
    /// </summary>
    internal Func<ICharacter, bool>? ShowWhen { get; init; }

    /// <summary>Self chips: while this holds, the chip asks for a creature from <see cref="RangeTiles"/> and
    /// <see cref="TargetFilter"/> before it fires (Escape from one of several holders). Null always fires at once.</summary>
    internal Func<ICharacter, bool>? PickTargetWhen { get; init; }

    /// <summary>Actor-dependent rule facts the chip tooltip adds under the action's description
    /// (Hide's Stealth bonus and the observers it rolls against). Null adds nothing.</summary>
    internal Func<ICharacter, string>? HoverFacts { get; init; }

    /// <summary>How the player picks what the chip affects.</summary>
    internal required TargetingKind Kind { get; init; }

    /// <summary>How the chip resolves once a target is picked.</summary>
    internal required SkillExecutionMode Mode { get; init; }

    /// <summary>
    /// Builds a per-call engine action instance. These SkillActionBase subclasses ship WITHOUT
    /// cost/target metadata (it's a construction-site concern), so the factory configures it: all
    /// cost 1; Trip/Demoralize target enemies; Battle Medicine targets allies including self. The
    /// engine maneuver/feat actions author their own name/cost/traits in their constructors.
    /// </summary>
    internal required Func<BaseAction> Factory { get; init; }

    internal BaseAction CreateAction()
    {
        var action = Factory();
        action.ActionId = Id;
        return action;
    }

    /// <summary>
    /// Radius the chip scans for creature targets, in tiles. Null when the chip picks no creature
    /// (self actions and Shielded Stride, whose tiles come from the movement executor).
    /// </summary>
    internal Func<ICharacter, int>? RangeTiles { get; init; }

    /// <summary>MoveTile chips: the squares the owned action can move the actor to.</summary>
    internal Func<SkillActions, ICharacter, BaseAction, HashSet<PF2eVec>>? MoveTiles { get; init; }

    /// <summary>MoveTile chips: move the actor to the picked square with the owned action.</summary>
    internal Func<SkillActions, ICharacter, BaseAction, PF2eVec, Task<ActionExecutionResult>>? MoveTo { get; init; }

    /// <summary>True to scan foes, false to scan allies (the actor included).</summary>
    internal bool TargetsEnemies { get; init; } = true;
    internal bool TargetsAny { get; init; }

    /// <summary>Prepare one synchronous target query. Its predicate is reused for all candidates.</summary>
    internal Func<SkillActions, ICharacter, Func<ICharacter, bool>>? TargetFilter { get; init; }

    /// <summary>
    /// Why the legal-target set is empty, for the chip tooltip. Recall Knowledge and Battle Medicine
    /// read the board here to disambiguate "nobody in range" from "everyone in range filtered out"
    /// (attempted species / already-treated allies) — both facts the player already owns.
    /// </summary>
    internal required Func<ICharacter, string> NoTargetReason { get; init; }
}

