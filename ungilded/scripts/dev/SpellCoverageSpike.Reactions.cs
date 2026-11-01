using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Conditions;
using PF2e.Equipment;
using PF2e.RuleEvents.Contexts;
using PF2e.Spellcasting.Reactions;
using PF2e.RuleEvents.Reactions;
using PF2e.Spellcasting.Catalog;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Reaction spells: offer each one a trigger of its kind and cast it through ReactionSpells.</summary>
public partial class SpellCoverageSpike
{
    private static readonly DamageType[] TriggerDamageTypes =
        { DamageType.Fire, DamageType.Slashing, DamageType.Piercing, DamageType.Bludgeoning };

    private static IEnumerable<ReactionSpellTrigger> Triggers(ReactionSpellTriggerKind kind, Arena a)
    {
        var friends = new ICharacter[] { a.Caster, a.Ally };
        switch (kind)
        {
            case ReactionSpellTriggerKind.BeforeSpellDefense:
                var fire = SpellCatalog.Create("ignition");
                var fireSource = new PF2e.Spellcasting.SpellcastingSource
                {
                    SourceName = "Spike arcane spellcasting", Tradition = SpellcastingTradition.Arcane,
                    CastingType = SpellcastingType.Innate, ProgressionFormula = SpellProgressionFormula.Explicit,
                    PrintedSpellDC = 17, PrintedSpellAttackBonus = 7, CantripsKnown = 1,
                };
                a.Enemy.Spellcasting ??= new PF2e.CharacterComponents.Spellcasting(a.Enemy, creature: a.Enemy.CreatureStats);
                a.Enemy.Spellcasting.Sources.Add(fireSource);
                a.Enemy.Spellcasting.Cantrips.Add(fire);
                a.Enemy.Spellcasting.InitializeSlots();
                fire.CastingSource = fireSource;
                var pending = new SpellContext
                {
                    Caster = a.Enemy, CurrentTarget = a.Ally, Targets = new List<ICharacter> { a.Ally },
                    SourceAction = fire, Spell = fire.Spell,
                    CastLevel = fire.Spell.GetEffectiveLevel(a.Enemy.StatProvider.Level),
                };
                a.Probe = () => pending.Counteracted ? "counteracted Ignition before the ally's defense roll" : null;
                yield return new ReactionSpellTrigger(kind)
                {
                    Source = a.Enemy, Subject = a.Ally, SourceAction = fire, SpellContext = pending,
                };
                break;
            case ReactionSpellTriggerKind.BeforeCheck:
                yield return new ReactionSpellTrigger(kind) { Subject = a.Caster, Source = a.Caster,
                    SourceAction = new SeekAction(), IsPerceptionCheck = true };
                break;
            case ReactionSpellTriggerKind.BeforeSavingThrow:
                var emotion = SpellCatalog.Create("fear");
                var effect = new SharedSaveEffect(new[] { a.Ally }, (recipient, degree) =>
                {
                    if (degree < DegreeOfSuccess.CriticalSuccess)
                        recipient.Conditions.AddCondition(ConditionDatabase.Instance.Frightened, value: 3 - (int)degree, source: a.Enemy);
                    return Task.CompletedTask;
                });
                yield return new ReactionSpellTrigger(kind) { Source = a.Enemy, Subject = a.Ally, SourceAction = emotion,
                    SaveContext = new SaveReactionContext { Source = a.Enemy, Target = a.Ally, Action = emotion, EffectKey = effect } };
                break;
            case ReactionSpellTriggerKind.Damage:
                foreach (var subject in friends)
                foreach (var type in TriggerDamageTypes)
                    yield return new ReactionSpellTrigger(kind)
                    {
                        Source = a.Enemy, Subject = subject,
                        Damage = new DamageResult
                        {
                            TotalDamage = 12, DamageType = type, Cause = DamageCause.Strike, UsedAttackRoll = true,
                            WasCritical = true, SavingThrowType = SavingThrow.Reflex, Source = a.Enemy,
                        },
                    };
                break;
            case ReactionSpellTriggerKind.RangedAttack:
                foreach (var subject in friends)
                    yield return new ReactionSpellTrigger(kind)
                    {
                        Source = a.Enemy, Subject = subject, Strike = new StrikeContext { Attacker = a.Enemy, Defender = subject },
                    };
                var crossbow = new WeaponInstance(new WeaponDefinition { ItemId = "spike-crossbow", ItemName = "Crossbow", Reload = 1 });
                yield return new ReactionSpellTrigger(kind)
                {
                    Source = a.Ally, Subject = a.Enemy, Strike = new StrikeContext { Attacker = a.Ally, Defender = a.Enemy, Weapon = crossbow },
                };
                break;
            case ReactionSpellTriggerKind.Falling:
                foreach (var subject in friends)
                    yield return new ReactionSpellTrigger(kind)
                    {
                        Subject = subject, Fall = new FallDamageContext { Target = subject, OriginalFallFeet = 30, EffectiveFallFeet = 30 },
                    };
                break;
            case ReactionSpellTriggerKind.SaveCriticalFailure:
                yield return new ReactionSpellTrigger(kind) { Source = a.Enemy, Subject = a.Caster };
                break;
            case ReactionSpellTriggerKind.MeleeMiss:
                yield return new ReactionSpellTrigger(kind) { Source = a.Enemy, Subject = a.Caster,
                    ResolvedAttack = new AttackResolvedContext { Attacker = a.Enemy, Target = a.Caster, AttackType = AttackType.Melee,
                        Degree = DegreeOfSuccess.Failure, IsMeleeAttack = true } };
                break;
            case ReactionSpellTriggerKind.StrideEnd:
                foreach (var subject in friends)
                    yield return new ReactionSpellTrigger(kind) { Source = subject, Subject = subject, Direction = new PF2eVec(1, 0) };
                break;
            default:
                foreach (var subject in friends)
                    yield return new ReactionSpellTrigger(kind) { Subject = subject, Label = "spike" };
                break;
        }
    }

    /// <summary>Completed when a trigger of the spell's kind let it cast; the note names what the trigger changed.</summary>
    private static async Task<(ActionExecutionResult Result, string? Note)> CastReaction(Arena a, ReactionSpellCastAction spell)
    {
        var trigger = Triggers(spell.TriggerKind, a).FirstOrDefault(t => ReactionSpells.CanCast(a.Caster, spell, t));
        if (trigger == null) return (ActionExecutionResult.Rejected, $"no {spell.TriggerKind} trigger lets it cast");
        int damage = trigger.Damage?.TotalDamage ?? 0, fall = trigger.Fall?.EffectiveFallFeet ?? 0;
        bool hidden = trigger.Strike?.ConcealmentMiss ?? false;
        int followUps = trigger.Strike?.AfterResolution.Count ?? 0;
        bool cast = await ReactionSpells.CastAsync(a.Caster, spell, trigger);
        if (!cast) return (ActionExecutionResult.Rejected, "ReactionSpells.CastAsync returned false");
        var changes = new List<string>();
        if (trigger.CheckFortune) changes.Add("fortune on the triggering check");
        if (spell.SpellId == "protectors-sacrifice" && trigger.Subject != null && trigger.Damage != null)
        {
            int before = a.Caster.Health.CurrentHP;
            trigger.Subject.Health.TakeDamage(trigger.Damage);
            if (a.Caster.Health.CurrentHP < before) changes.Add($"redirected {before - a.Caster.Health.CurrentHP} damage");
        }
        if (trigger.SaveContext?.EffectKey is SharedSaveEffect shared)
        {
            var result = await shared.CompleteSaveAsync(a.Ally, DegreeOfSuccess.Failure);
            changes.Add($"shared emotion outcome {result}");
        }
        if ((trigger.Damage?.TotalDamage ?? 0) != damage) changes.Add($"trigger damage {damage} -> {trigger.Damage!.TotalDamage}");
        if ((trigger.Fall?.EffectiveFallFeet ?? 0) != fall) changes.Add($"fall {fall} -> {trigger.Fall!.EffectiveFallFeet} ft");
        if ((trigger.Strike?.ConcealmentMiss ?? false) != hidden) changes.Add("strike concealment");
        if ((trigger.Strike?.AfterResolution.Count ?? 0) != followUps) changes.Add("step queued after the Strike");
        return (ActionExecutionResult.Completed, changes.Count > 0 ? string.Join("; ", changes) : null);
    }
}
