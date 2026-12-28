using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Presets;

namespace Ungilded.Rules;

/// <summary>Exploit Vulnerability and the chalice. <see cref="ClassAction"/> has paid their cost.</summary>
internal static class ThaumaturgeActions
{
    private const string Sip = "sip", Drain = "drain";
    private const int LeastSip = 3;

    internal static IReadOnlyList<ActionOption> ChaliceOptions(ICharacter actor)
    {
        int level = actor.StatProvider.Level;
        int extra = IntensifyVulnerability.FillsChalice(actor) ? level : 0;
        bool adept = RosterFeats.Has(actor, ImplementAdept.Chalice);
        string Wounded(int amount) => adept ? $" It is {amount} after a foe's piercing or slashing critical hit, or bleed damage." : "";
        var sip = new ActionOption(Sip, "Sip", $"The drinker gains {SipAmount(level) + extra} temporary HP until the end of your next turn.{Wounded(2 * level + extra)}");
        return WayfarerFeature.State(actor).ChaliceDrained ? [sip]
            : [new(Drain, "Drain", $"The drinker regains {3 * level + 2 * extra} HP. The chalice then holds only sips for 10 minutes.{Wounded(5 * level + 2 * extra)}"), sip];
    }

    private static int SipAmount(int level) => System.Math.Max(LeastSip, level);

    internal static void Drink(ICharacter actor, ICharacter target, string? option)
    {
        var state = WayfarerFeature.State(actor);
        state.ChaliceUsed = true;
        int level = actor.StatProvider.Level, extra = IntensifyVulnerability.FillsChalice(actor) ? level : 0;
        bool wounded = ImplementAdept.IsWounded(actor, target);
        if (option == Drain && !state.ChaliceDrained) { state.ChaliceDrained = true; target.Health.Heal((wounded ? 5 : 3) * level + 2 * extra); return; }
        SpellEffects.Apply(new SpellEffectDefinition
        {
            Id = "chalice-sip", Name = "Chalice", Duration = SpellEffectDuration.UntilCasterNextTurnEnd,
            Grants = { new TemporaryHitPointsGrant((wounded ? 2 * level : SipAmount(level)) + extra) },
        }, target, actor);
    }

    internal static int AntithesisWeakness(ICharacter actor) => 2 + actor.StatProvider.Level / 2;

    /// <summary>The highest weakness that has a damage type or a kind, or null.</summary>
    private static DamageAffinity? MortalWeakness(ICharacter target)
        => target.DefenseProfile?.AllWeaknesses.Where(weakness => weakness.Value > 0).OrderByDescending(weakness => weakness.Value)
            .Select(weakness => (DamageAffinity?)weakness).FirstOrDefault();

    internal static async Task<ActionExecutionResult> Exploit(EncounterRuntime runtime, ICharacter actor, ICharacter target, BaseAction action)
    {
        var state = WayfarerFeature.State(actor);
        state.ExploitUsed = true; state.Prey = null; state.Mortal = null;
        int level = actor.StatProvider.Level;
        var check = await SkillCheckResolver.ResolveVsDCAsync(actor, Skill.Occultism, PF2eRules.GetDCByLevel(target.StatProvider.Level), false, action,
            baseBonusOverride: level + LoreRank(level) + (actor.Stats.Charisma - 10) / 2, checkLabel: "Esoteric Lore");
        FeatEncounter.Ward(actor, target, check.Degree);
        if (check.Degree == DegreeOfSuccess.CriticalFailure)
        {
            actor.Conditions?.AddCondition(ConditionDatabase.Instance.OffGuard, duration: 1, source: actor, durationTypeOverride: DurationType.SourceTurnStart);
            return ActionExecutionResult.Completed;
        }
        state.Prey = target;
        if (check.Degree < DegreeOfSuccess.Success || MortalWeakness(target) is not { } weakness) return ActionExecutionResult.Completed;
        string mortal = $"Mortal weakness: {weakness.Subject} {weakness.Value}", personal = $"Personal antithesis: {AntithesisWeakness(actor)}";
        string[] choices = weakness.Value >= AntithesisWeakness(actor) ? [mortal, personal] : [personal, mortal];
        if (await runtime.Choices.RequestOption(actor, action.ActionName, choices) == mortal) state.Mortal = weakness;
        return ActionExecutionResult.Completed;
    }

    /// <summary>Esoteric Lore: trained at level 1, expert at 3, master at 7.</summary>
    private static int LoreRank(int level) => level >= 7 ? 6 : level >= 3 ? 4 : 2;

    /// <summary>The extra damage the exploited weakness adds to a Strike against <paramref name="target"/>, or 0.</summary>
    internal static int Weakness(ICharacter actor, ICharacter target, ICollection<DamageType> strikeTypes)
    {
        var state = WayfarerFeature.State(actor);
        if (state.Mortal is not { } mortal) return FeatEncounter.SameAntithesis(actor, target) ? AntithesisWeakness(actor) : 0;
        if (target != state.Prey && !SameCreature(state.Prey, target)) return 0;
        bool alreadyApplies = mortal.Kind == null && mortal.Material == DamageMaterial.None && strikeTypes.Contains(mortal.Type);
        return alreadyApplies ? 0 : mortal.Value;
    }

    /// <summary>The damage types a Strike already deals, which an extra weakness must not repeat.</summary>
    internal static ICollection<DamageType> StrikeTypes(PF2e.RuleEvents.Contexts.DamageRollContext strike)
        => strike.BonusDamage.Select(bonus => bonus.Type).Append(strike.Weapon?.WeaponDef.DamageType ?? DamageType.Untyped).ToHashSet();

    private static bool SameCreature(ICharacter? prey, ICharacter target)
        => prey?.CreatureStats?.CreatureId is { Length: > 0 } id && target.CreatureStats?.CreatureId == id;
}
