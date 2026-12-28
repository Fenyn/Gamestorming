using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Grid;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>Evolution Surge's choices, and the runes the eidolon shares with its summoner (Impossible Magic).</summary>
public sealed partial class EidolonLink
{
    private const int SurgeTurns = 10, SurgeSpeed = 20, SwimCap = 30, ScentFeet = 30;
    private const int SecondTier = 3, ThirdTier = 5;

    private static readonly (int Rank, ActionOption Option)[] Surges =
    {
        (1, new("speed", "Speed", "+20-foot status bonus to its Speed.")),
        (1, new("darkvision", "Darkvision", "Low-light vision and darkvision.")),
        (1, new("scent", "Scent", "Imprecise scent out to 30 feet.")),
        (1, new("swim", "Swim", "A swim Speed equal to its land Speed, 30 feet at most. It can breathe underwater.")),
        (SecondTier, new("large", "Large", "It becomes Large. Its reach is 10 feet.")),
        (SecondTier, new("climb", "Climb", "A climb Speed equal to its land Speed.")),
        (ThirdTier, new("huge", "Huge", "It becomes Huge. Its reach is 15 feet.")),
        (ThirdTier, new("fly", "Fly", "A fly Speed equal to its Speed.")),
    };

    private int _surgeUntil;
    private SpellEffectInstance? _surge;
    private CreatureSize? _sizeBefore;
    private bool _resized;

    internal static IReadOnlyList<ActionOption> SurgeOptions(ICharacter owner)
        => Surges.Where(surge => surge.Rank <= (owner.StatProvider.Level + 1) / 2).Select(surge => surge.Option).ToList();

    /// <summary>A size only fits where the board has room for it.</summary>
    public bool CanSurge(string? key) => CanAct && (SizeOf(key) is not { } size
        || _grid.CanCreatureFit(Eidolon.GridPosition, CreatureSizeHelper.GetTileWidth(size), ignore: Eidolon));

    private static CreatureSize? SizeOf(string? key) => key switch { "large" => CreatureSize.Large, "huge" => CreatureSize.Huge, _ => null };

    /// <summary>Start one evolution for a minute. It replaces the last one.</summary>
    public void Surge(string? key)
    {
        EndSurge();
        _surgeUntil = WayfarerFeature.State(Owner).Turns + SurgeTurns;
        if (SizeOf(key) is { } size) { _sizeBefore = Eidolon.Stats.SizeOverride; _resized = true; Resize(size); return; }
        var effect = new SpellEffectDefinition { Id = "evolution-surge", Name = "Evolution Surge", Duration = SpellEffectDuration.Minutes };
        effect.Grants.AddRange(key switch
        {
            "darkvision" => new SpellEffectGrant[] { SenseGrant.LowLightVision(), SenseGrant.Darkvision() },
            "scent" => [SenseGrant.Scent(ScentFeet)],
            "swim" => [new SpeedGrant(MovementMode.Swim, Math.Min(SwimCap, StatsCalculator.GetEffectiveSpeed(Eidolon)))],
            "climb" => [SpeedGrant.EqualToSpeed(MovementMode.Climb)],
            "fly" => [SpeedGrant.EqualToSpeed(MovementMode.Fly)],
            _ => [new ModifierGrant(StatType.Speed, ModifierType.Status, SurgeSpeed)],
        });
        _surge = SpellEffects.Apply(effect, Eidolon, Owner);
    }

    /// <summary>The start of the summoner's turn.</summary>
    public void Tick()
    {
        EndTandem();
        if (WayfarerFeature.State(Owner).Turns >= _surgeUntil) EndSurge();
    }

    private void EndSurge()
    {
        if (_surge != null) SpellEffects.End(_surge);
        _surge = null;
        if (!_resized) return;
        _resized = false;
        Resize(_sizeBefore);
    }

    private void Resize(CreatureSize? size)
    {
        bool placed = IsManifested && _grid.GetTile(Eidolon.GridPosition) != null;
        if (placed) _grid.RemoveCreature(Eidolon);
        Eidolon.Stats.SizeOverride = size;
        Eidolon.InvalidateSizeCache();
        if (placed) _grid.PlaceCreature(Eidolon, Eidolon.GridPosition);
    }

    /// <summary>The eidolon's attacks carry the runes of the weapon its summoner holds, and its body the armor's.</summary>
    private void ShareRunes()
    {
        var held = Owner.Equipment?.MainHandWeapon;
        foreach (var attack in new[] { Eidolon.Equipment?.MainHandWeapon, _jab, _slash })
        {
            if (attack == null || held == null) continue;
            attack.PotencyBonus = held.PotencyBonus;
            attack.Striking = held.Striking;
            attack.PropertyRunes.Clear();
            attack.PropertyRunes.AddRange(held.PropertyRunes);
        }
        if (Owner.Equipment?.WornArmor is { } armor && Eidolon.Equipment?.WornArmor is { } hide) hide.PotencyBonus = armor.PotencyBonus;
    }

    /// <summary>Weapon damage dice of its stone fist, which Boost Eidolon counts.</summary>
    public int DamageDice => Eidolon.Equipment?.MainHandWeapon?.GetEffectiveDamageDice().NumberOfDice ?? 1;
}
