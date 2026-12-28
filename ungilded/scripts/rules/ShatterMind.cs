using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>An area spell that spares the caster's own side.</summary>
internal interface IEnemiesOnlyArea { }

/// <summary>The Silent Whisper's deeper psi cantrip. The amped form is a separate spell that costs a Focus Point.</summary>
internal sealed class ShatterMind : SpellCastAction, IEnemiesOnlyArea
{
    internal const string Id = "shatter-mind", Amped = "amped-shatter-mind";
    private const int Cone = 15, AmpedDie = 10, Die = 4;
    private static readonly int[] AmpedCones = [60, 30];

    public override bool SupportsIsolatedExecution => true;
    public override bool SupportsExplicitExecutionResults => true;
    protected override SpellCastAction CreateExecutionInstance() => new ShatterMind();

    /// <summary>Gives a psychic with the feature both forms. Every refresh of the hero's spells calls it again.</summary>
    internal static void Teach(ICharacter psychic)
    {
        if (psychic.Spellcasting is not { } casting || !Presets.RosterFeats.Has(psychic, Id)) return;
        if (casting.Cantrips.All(spell => spell.SpellId != Id)) casting.Cantrips.Add(Create(amped: false));
        if (casting.LeveledSpells.All(spell => spell.SpellId != Amped)) casting.LeveledSpells.Add(Create(amped: true));
    }

    internal static ShatterMind Create(bool amped)
    {
        var dice = new DiceFormula(1, amped ? AmpedDie : Die, 0);
        return new ShatterMind
        {
            SpellId = amped ? Amped : Id, ActionName = amped ? "Amped Shatter Mind" : "Shatter Mind", ActionCostCount = 2,
            Description = amped ? "1d10 mental damage per spell rank to each foe in a 30-foot or 60-foot cone, basic Will save. A failure also leaves the foe stupefied 1 until your next turn, or 2 on a critical failure. Costs 1 Focus Point."
                : "1d4 mental damage per spell rank to each foe in a 15-foot cone, basic Will save.",
            RequiresAreaTarget = true, TargetMode = TargetMode.Enemies, Area = Shape(Cone),
            Traits = new TraitCollection(new[] { "concentrate", "manipulate", "mental", "psychic" }
                .Select(trait => new TraitDefinition { TraitId = trait, DisplayName = char.ToUpperInvariant(trait[0]) + trait[1..] }).ToArray()),
            Spell = new SpellDefinition
            {
                Identity = new SpellIdentity { SpellName = amped ? "Amped Shatter Mind" : "Shatter Mind" },
                SpellLevel = amped ? 1 : 0, IsFocusSpell = amped, Rarity = "uncommon", Remaster = true,
                DefenseType = SpellDefenseType.BasicSave, SaveType = SavingThrow.Will, DamageType = DamageType.Mental,
                DamageFormula = dice, HeightenIncrement = 1, HeightenBonusDamage = dice,
                ConditionEffect = amped ? new SpellConditionEffect
                {
                    Condition = ConditionDatabase.Instance.Stupefied, ValueOnFailure = 1, ValueOnCritFailure = 2, DurationInRounds = 1,
                    DurationKind = SpellConditionDuration.Rounds,
                } : null,
                CostVariants = amped ? AmpedCones.Select(feet => new SpellCostVariant
                {
                    Label = $"{feet} ft", ActionCost = 2, IsAreaEffect = true, Area = Shape(feet), TargetMode = TargetMode.Enemies,
                    DamageFormula = dice, HeightenBonusDamage = dice,
                }).ToList() : null,
            },
        };
    }

    private static AreaDefinition Shape(int feet) => new() { Type = AreaType.Cone, SizeInFeet = feet };

    /// <summary>The caster's own side takes nothing, whoever built the area.</summary>
    protected override bool ValidateCastTargets(SpellContext ctx)
    {
        Spare(ctx.Caster, ctx.Targets as List<ICharacter>);
        Spare(ctx.Caster, ctx.AreaResult?.AffectedCharacters);
        return true;
    }

    internal static void Spare(ICharacter caster, List<ICharacter>? inArea) => inArea?.RemoveAll(c => !ConfusedRules.TreatsAsEnemy(caster, c));
}
