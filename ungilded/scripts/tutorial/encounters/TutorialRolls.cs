using System.Collections.Generic;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// The d20 that gives a wanted degree for the rolls the Prologue scripts force, read from the live
/// numbers: a Strike (MAP, off-guard and range included), a Reactive Strike (which takes no MAP), a
/// bomb throw and the DC 15 flat check. Call right before the roll. Null means no d20 gives the
/// degree; the roll then stays live.
/// </summary>
internal static class TutorialRolls
{
    /// <summary>The DC of a persistent damage recovery check and of trained Treat Wounds.</summary>
    internal const int FlatDc = 15;

    internal static int? Strike(ICharacter attacker, ICharacter target, DegreeOfSuccess degree, int? mapOverride = null)
    {
        TutorialDice.WarnIfFlatCheck(attacker, target);
        var ctx = AttackResolver.PreviewStrike(attacker, target,
            creatureStrikeIndex: StrikeActions.CreatureStrikeIndex(attacker), mapOverride: mapOverride);
        return TutorialHooks.D20ForCheck(ctx.EffectiveBonus, ctx.TargetAC, degree);
    }

    /// <summary>A reaction Strike never takes the multiple attack penalty.</summary>
    internal static int? ReactionStrike(ICharacter attacker, ICharacter target, DegreeOfSuccess degree)
        => Strike(attacker, target, degree, mapOverride: 0);

    internal static int? Bomb(ICharacter thrower, ICharacter target, BombDefinition bomb, DegreeOfSuccess degree)
    {
        TutorialDice.WarnIfFlatCheck(thrower, target);
        var ctx = AttackResolver.PreviewStrike(thrower, target, new WeaponInstance(bomb.ToWeaponDefinition(null)),
            sourceAction: new ThrowBombAction(bomb));
        return TutorialHooks.D20ForCheck(ctx.EffectiveBonus, ctx.TargetAC, degree);
    }

    /// <summary>The bomb's damage dice at their average face, so a forced throw rolls nothing live.
    /// Empty for a bomb with flat damage (the lesser acid flask).</summary>
    internal static int[] BombDice(BombDefinition bomb)
    {
        var dice = bomb.Damage;
        var faces = new int[System.Math.Max(0, dice?.NumberOfDice ?? 0)];
        for (int i = 0; i < faces.Length; i++) faces[i] = (dice!.DieSize + 1) / 2;
        return faces;
    }

    internal static int? Flat(DegreeOfSuccess degree) => TutorialHooks.D20ForCheck(0, FlatDc, degree);

    /// <summary>True when the target is off-guard to the attacker's next Strike (flanked, for one).</summary>
    internal static bool OffGuardTo(ICharacter attacker, ICharacter target)
        => AttackResolver.PreviewStrike(attacker, target,
            creatureStrikeIndex: StrikeActions.CreatureStrikeIndex(attacker)).IsOffGuard;

    /// <summary>True when this d20 makes the Strike a critical failure only through the natural 1:
    /// its total alone misses the AC by less than 10.</summary>
    internal static bool FumbleByNaturalOne(ICharacter attacker, ICharacter target, int? d20)
    {
        var ctx = AttackResolver.PreviewStrike(attacker, target,
            creatureStrikeIndex: StrikeActions.CreatureStrikeIndex(attacker));
        return d20 == 1 && 1 + ctx.EffectiveBonus > ctx.TargetAC - 10;
    }

    /// <summary>
    /// Weapon dice for a plain hit that brings the target to 0 HP, lowest faces first that do it,
    /// each die at its maximum when no faces can. The flat part and the dice come from the engine's
    /// attack preview; the target's weakness or resistance to the weapon's damage type is applied.
    /// <paramref name="extraDie"/> adds one more die of that size after the weapon dice (Sneak
    /// Attack), 0 for none.
    /// </summary>
    internal static int[] KillDice(ICharacter attacker, ICharacter target, int extraDie = 0)
    {
        var weapon = WeaponAttackCalculator.ResolveWeapon(attacker);
        var dice = weapon.GetEffectiveDamageDice();
        var preview = CombatPreviewCalculator.CalculateAttackPreview(attacker, target);
        int flat = preview.DamageMin - dice.NumberOfDice;
        var defense = target.DefenseProfile;
        int iwr = (defense?.GetWeakness(weapon.DamageType) ?? 0) - (defense?.GetResistance(weapon.DamageType) ?? 0);
        var sizes = new List<int>();
        for (int i = 0; i < dice.NumberOfDice; i++) sizes.Add(dice.DieSize);
        if (extraDie > 0) sizes.Add(extraDie);
        int need = (target.Health?.CurrentHP ?? 0) - flat - iwr;
        var faces = new int[sizes.Count];
        for (int i = 0; i < sizes.Count; i++)
        {
            int left = sizes.Count - i - 1;
            faces[i] = System.Math.Clamp(need - left, 1, sizes[i]);
            need -= faces[i];
        }
        return faces;
    }
}
