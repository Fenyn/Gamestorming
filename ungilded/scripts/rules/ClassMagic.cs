using System.Linq;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Effects;

namespace Ungilded.Rules;

internal static class ClassMagic
{
    internal static bool IsHex(string id) => id is "clinging-ice" or "life-boost" or "blood-ward" or "veil-of-dreams" or "needle-of-vengeance" or "elemental-betrayal";

    /// <summary>A Needle of Vengeance needs a named creature other than the foe; the other hexes take any target their range allows.</summary>
    internal static bool CanHex(ICharacter witch, ICharacter? target, string id, string? option)
        => target == null || id != "needle-of-vengeance" || option == null || WitchHexes.Key(target) != option;

    internal static SpellCastAction? Build(ClassActionSpec spec, ICharacter caster, string? option = null)
    {
        int rank = (caster.StatProvider.Level+1)/2;
        int dice, size;
        DamageType type;
        SavingThrow save = SavingThrow.Reflex;
        int flat = 0;
        switch (spec.Id)
        {
            case "clinging-ice": dice=rank; size=4; type=DamageType.Cold; save=SavingThrow.Reflex; break;
            case "amped-daze": dice=1+2*((rank-1)/2); size=10; type=DamageType.Mental; save=SavingThrow.Will; break;
            case "blood-ward": case "elemental-betrayal": case "needle-of-vengeance": return Hex(spec, caster, option, save: null);
            case "veil-of-dreams": return Hex(spec, caster, option, SavingThrow.Will);
            case "force-fang": dice=flat=1+(rank-1)/2; size=4; type=DamageType.Force; break;
            default: return null;
        }
        // Construct per execution. Its formula is already heightened, so the shared source spell
        // and other characters' casts cannot be mutated by an amp. UnleashPsycheFeature adds the psyche bonus.
        return new HexSpell(spec.Id, option)
        {
            SpellId = spec.Id, ActionName = spec.Name, Description = spec.Description,
            ActionCostCount = spec.Cost, RequiresTarget = true, TargetMode = TargetMode.Enemies,
            Area = new AreaDefinition { RangeInFeet = spec.Range*5 },
            Traits = new TraitCollection(new[]
            {
                new TraitDefinition { TraitId=flat>0?"force":"concentrate",DisplayName=flat>0?"Force":"Concentrate" },
                new TraitDefinition { TraitId="manipulate",DisplayName="Manipulate" },
            }.Concat(flat > 0 ? [] : [new TraitDefinition { TraitId = type == DamageType.Cold ? "cold" : "mental" }])),
            Spell = new SpellDefinition
            {
                SpellLevel = spec.Focus>0 ? 1 : 0, IsFocusSpell = spec.Focus>0,
                DefenseType = flat>0 ? SpellDefenseType.None : SpellDefenseType.BasicSave,
                Duration = IsHex(spec.Id) ? SpellDuration.Sustained : SpellDuration.Instantaneous,
                SustainEffect = IsHex(spec.Id) ? new FreezingRime() : null,
                SaveType = save, DamageType = type, DamageFormula = new DiceFormula(dice,size,flat),
            },
        };
    }

    /// <summary>A hex that deals no damage: its whole effect is <see cref="WitchHexes.Effect"/>.</summary>
    private static HexSpell Hex(ClassActionSpec spec, ICharacter caster, string? option, SavingThrow? save) => new(spec.Id, option)
    {
        SpellId = spec.Id, ActionName = spec.Name, Description = spec.Description, ActionCostCount = spec.Cost, RequiresTarget = true,
        TargetMode = spec.Ally ? TargetMode.Allies : TargetMode.Enemies, CanTargetSelf = spec.Ally,
        Area = new AreaDefinition { RangeInFeet = spec.Range * PF2eRules.FeetPerTile },
        Traits = new ClassAction(spec).Traits,
        Spell = new SpellDefinition
        {
            SpellLevel = (caster.StatProvider.Level + 1) / 2, IsFocusSpell = true, Duration = SpellDuration.Sustained, SustainEffect = new FreezingRime(),
            DefenseType = save == null ? SpellDefenseType.None : SpellDefenseType.Save, SaveType = save ?? SavingThrow.Will,
        },
    };

    private sealed class HexSpell(string id, string? option) : SpellCastAction
    {
        public override bool SupportsIsolatedExecution => true;
        public override bool SupportsExplicitExecutionResults => true;
        protected override SpellCastAction CreateExecutionInstance() => new HexSpell(id, option);
        protected override void OnSpellEffectApplied(ICharacter caster, ICharacter target, DegreeOfSuccess degree)
        {
            base.OnSpellEffectApplied(caster,target,degree);
            if (IsHex(id))
            {
                int rank = (caster.StatProvider.Level + 1) / 2;
                if (WitchHexes.Effect(id, option, caster, target, rank, degree) is { } effect && target.Health?.IsDead != true)
                    SpellEffects.Apply(new SpellEffectRequest { Definition = effect, Owner = target, Caster = caster, SourceSpell = this, SourceSpellId = id, Rank = rank });
                else caster.Spellcasting?.SustainedSpells?.RemoveSpell(this);
            }
            if (id == "amped-daze" && degree == DegreeOfSuccess.CriticalFailure)
                target.Conditions.AddCondition(ConditionDatabase.Instance.Stunned,1,source:caster);
        }

        /// <summary>The amp opens the mind before the damage lands, so the weakness counts for this spell too.</summary>
        protected override System.Threading.Tasks.Task DeliverSpellDamageAsync(SpellContext ctx, DamageResult damage)
        {
            if (id == "amped-daze" && ctx.Degree <= DegreeOfSuccess.Failure)
            {
                int extra = ((ctx.Caster.StatProvider.Level + 1) / 2 - 1) / 2;
                SpellEffects.Apply(new SpellEffectDefinition
                {
                    Id = id, Name = "Amped Daze", Harmful = true, Duration = SpellEffectDuration.UntilTargetNextTurnEnd,
                    Grants =
                    {
                        new WeaknessGrant(DamageType.Mental, (ctx.Degree == DegreeOfSuccess.CriticalFailure ? 3 : 1) + extra),
                        new ModifierGrant(StatType.Will, ModifierType.Status, -1),
                    },
                }, ctx.CurrentTarget, ctx.Caster);
            }
            return base.DeliverSpellDamageAsync(ctx, damage);
        }
    }
}
