using System.Collections.Generic;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>Chance of each degree of the roller's own roll, 0-100, in the dice panel's zone order: crit
/// failure (zone 0) to crit success (zone 3). <see cref="EnemyRoll"/> is true when an enemy rolls (the
/// target's save, a foe's Strike), so the roll tones read from the party's side.</summary>
public sealed record Bands(float CritFailure, float Failure, float Success, float CritSuccess, bool EnemyRoll)
{
    public float this[int zone] => zone switch { 0 => CritFailure, 1 => Failure, 2 => Success, _ => CritSuccess };

    public float SuccessOrBetter => Success + CritSuccess;

    public float FailureOrWorse => Failure + CritFailure;

    public float Total => CritFailure + Failure + Success + CritSuccess;

    public static Bands From(DegreeProbabilities p, bool enemyRoll)
        => new(p.CriticalFailure, p.Failure, p.Success, p.CriticalSuccess, enemyRoll);

    /// <summary>A crit failure that does nothing more than a failure (a Strike) folds into the failure.</summary>
    public Bands CritFailureAsFailure() => this with { Failure = Failure + CritFailure, CritFailure = 0 };
}

/// <summary>One named modifier, signed by its effect on the acting creature's chance.</summary>
public sealed record LedgerMod(string Label, int Value);

/// <summary>A targeting flat check folded into a roll: "Hidden DC 11", its pass chance and the hover sentence.</summary>
public sealed record FlatCheckInfo(string Tag, float PassChance, string? Note);

/// <summary>The earlier step a roll waits on, and the roll's chance once that step succeeds.</summary>
public sealed record Gate(string Label, float? ConditionalChance);

/// <summary>Who rolls: the actor's attack, the actor's check, or the target's save against the actor's DC.</summary>
public enum RollSide { Attack, Check, Save }

/// <summary>Everything one roll's hover lists: the gate, base bonus vs base defence, each modifier, the net,
/// the d20 face needed, the degree split and the flat check. A gated roll's bands assume the gate passed.
/// Null values are masked.</summary>
public sealed record RollLedger(
    string RollLabel, int RollBase, string DefenceLabel, int? DefenceBase,
    IReadOnlyList<LedgerMod> Mods, int? NeedFace, Bands? Bands, RollSide Side,
    FlatCheckInfo? FlatCheck = null, Gate? Gate = null)
{
    public int Net
    {
        get
        {
            int sum = 0;
            foreach (var mod in Mods) sum += mod.Value;
            return sum;
        }
    }
}

/// <summary>One roll row. <see cref="Chance"/> is the acting creature's success or better with every earlier
/// step folded in; <see cref="DefenceText"/> names the effective defence that chance is computed against.
/// <see cref="RollBonus"/> is the roller's total bonus. Null while masked.</summary>
public sealed record RollStep(string Label, string DefenceText, float? Chance, Bands? Bands, RollLedger Ledger, string? GatedBy,
    int RollBonus = 0);

public enum WarningKind { FlatCheck, Map, Cover }

/// <summary>A rest-state warning beside <see cref="Row"/>: "Hidden DC 11", "MAP -5", "Cover -2".</summary>
public sealed record Warning(WarningKind Kind, string Text, int Row, string Hover);

/// <summary>One part of the damage or one line of an effect: "Rapier" "1d6 piercing".</summary>
public sealed record ResultPart(string Label, string Amount);

/// <summary>What one degree does: a short strip label ("Fr2", "You prone") and the full text.</summary>
public sealed record DegreeEffect(string Short, string Full);

/// <summary>The result column. Damage is the range of a plain hit (or a failed save) after the known weakness
/// and resistance. <see cref="PerDegree"/> is indexed by the roller's zone, like <see cref="Bands"/>; null
/// entries change nothing. <see cref="RestCaption"/> sits over the value on the card ("Damage", "Effect",
/// "Healing"). <see cref="Formula"/> is the damage formula for the prompts that show one.</summary>
public sealed record ResultBlock(
    int? DamageMin, int? DamageMax, IReadOnlyList<ResultPart> Parts,
    IReadOnlyList<DegreeEffect?>? PerDegree, string? Effect, string LedgerTitle, string RestCaption, bool LabelStrip,
    string Formula = "")
{
    /// <summary>The main damage's type ("fire"), empty when nothing is dealt.</summary>
    public string Type { get; init; } = "";
}

/// <summary>The HP change the board's HP bars preview on <see cref="TargetId"/>: a loss of
/// <see cref="Min"/> to <see cref="Max"/>, or a gain when <see cref="Healing"/>.</summary>
public sealed record HpChange(int TargetId, int Hp, int MaxHp, int Min, int Max, bool Healing);

/// <summary>One forecast card: header, rolls in resolution order, result and warnings. <see cref="OtherTargets"/>
/// counts the creatures past the shown one an area or multi-target cast also affects. <see cref="Hover"/> is the
/// card's own hover sentence, for actions with no roll.</summary>
public sealed record Forecast(string Action, string Target, IReadOnlyList<RollStep> Rolls, ResultBlock? Result,
    IReadOnlyList<Warning> Warnings)
{
    /// <summary>The <see cref="PF2e.Core.ICharacter.UniqueId"/> of the creature the card names.</summary>
    public int TargetId { get; init; }
    public int OtherTargets { get; init; }

    /// <summary>One forecast for each creature a cast at several affects, the shown one included; empty for a single target.</summary>
    public IReadOnlyList<Forecast> Targets { get; init; } = System.Array.Empty<Forecast>();
    public HpChange? Hp { get; init; }
    public string? Hover { get; init; }

    /// <summary>The roll that decides the result: the last one.</summary>
    public RollStep? Deciding => Rolls.Count > 0 ? Rolls[^1] : null;
}
