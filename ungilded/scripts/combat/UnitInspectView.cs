using System.Collections.Generic;

namespace Ungilded.Combat;

/// <summary>
/// UI-facing snapshot of one combatant for hover inspection: name, team, HP, AC, and active
/// conditions as short display labels (e.g. "Frightened 2", "Prone", "Shield Raised"). Pure
/// Ungilded data — deliberately carries no PF2e engine types so a passive Control can render it.
///
/// <see cref="AcText"/> and <see cref="HpText"/> are the LINES to draw, already masked for
/// bestiary knowledge by <c>PlayerActionExecutor.GetUnitInspect</c>: an enemy species whose AC /
/// MaxHP the party has not recalled yet reads "AC ?" / "?/?". The raw <see cref="Ac"/>,
/// <see cref="Hp"/> and <see cref="MaxHp"/> numbers stay on the record for the HP BAR (its fill
/// ratio is board-visible information and is never hidden) and for the active-ally action bar,
/// which is always ungated.
/// </summary>
public sealed record UnitInspectView
{
    public required string Name { get; init; }
    public int TeamId { get; init; }

    /// <summary>Encounter letter of an enemy ("A"), empty for allies.</summary>
    public string Letter { get; init; } = "";

    /// <summary>The name without its encounter letter, drawn beside the letter badge.</summary>
    public string BaseName { get; init; } = "";

    /// <summary>True for a party member (<see cref="TeamId"/> 1). Allies are never knowledge-gated.</summary>
    public bool IsAlly { get; init; }

    public int Hp { get; init; }
    public int MaxHp { get; init; }
    public int Ac { get; init; }

    /// <summary>Actions left this turn and the turn's total; both 0 hides the pips (creatures,
    /// and heroes whose turn it is not).</summary>
    public int ActionsRemaining { get; init; }
    public int MaxActions { get; init; }

    /// <summary>The hero's reaction, ready or spent; None for creatures.</summary>
    public ReactionMark Reaction { get; init; } = ReactionMark.None;

    /// <summary>Character or creature level; 0 when unknown.</summary>
    public int Level { get; init; }

    /// <summary>"Lv 5", or "Lv ?" for an enemy whose journal page is not complete. Empty draws nothing.</summary>
    public string LevelText { get; init; } = "";

    /// <summary>False while <see cref="LevelText"/> hides the level.</summary>
    public bool LevelKnown { get; init; } = true;

    /// <summary>Class name for a hero ("Wizard"), empty for creatures.</summary>
    public string ClassName { get; init; } = "";

    /// <summary>Hero sheet id for the portrait, empty for creatures.</summary>
    public string HeroId { get; init; } = "";

    /// <summary>Enemy sprite folder for the portrait, empty for heroes. Set by the scene, which
    /// resolves creature art.</summary>
    public string SpriteFolder { get; init; } = "";
    public IReadOnlyList<string> Conditions { get; init; } = System.Array.Empty<string>();

    /// <summary>The AC line to draw: "AC 15", or "AC ?" while that species' AC is unrevealed.</summary>
    public required string AcText { get; init; }

    /// <summary>The HP fraction to draw: "4/10", or "?/?" while that species' MaxHP is unrevealed.</summary>
    public required string HpText { get; init; }

    /// <summary>Temporary HP; 0 draws nothing.</summary>
    public int TempHp { get; init; }

    /// <summary>The held shield: "Shield 20/20", "Shield 6/20 Broken", "Shield Destroyed". Empty
    /// draws nothing.</summary>
    public string ShieldText { get; init; } = "";

    /// <summary>The shield line's hover: its Hardness and Broken Threshold.</summary>
    public string ShieldHover { get; init; } = "";

    /// <summary>An enemy's AC, saves, weakness and abilities, "???" while unrevealed. Empty hides the
    /// rows; the tutorial turns them on.</summary>
    public IReadOnlyList<Ungilded.Knowledge.JournalFact> KnowledgeRows { get; init; }
        = System.Array.Empty<Ungilded.Knowledge.JournalFact>();

    /// <summary>"Same square: Rat Swarm A"; empty when the unit has its square to itself.</summary>
    public string SharingText { get; init; } = "";

    /// <summary>One line drawn beside the "???" rows; empty hides it.</summary>
    public string HiddenCallout { get; init; } = "";
}
