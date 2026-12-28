using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>Metal Strikes: the monk's unarmed attacks count as cold iron and silver.</summary>
public sealed class MetalStrikesFeature : SubscribedFeature<StrikeTraitsContext>
{
    public MetalStrikesFeature()
    {
        FeatureId = "metal-strikes"; DisplayName = "Metal Strikes"; Category = FeatureCategory.ClassFeature; LevelRequirement = 9;
        Description = "Your unarmed attacks count as cold iron and silver.";
    }

    protected override int SubscriptionPriority => RuleEventPriority.Bonus;
    protected override IRuleEventHandler<StrikeTraitsContext> CreateHandler(ICharacter character) => new Handler(character);

    private sealed class Handler(ICharacter owner) : IRuleEventHandler<StrikeTraitsContext>
    {
        public void HandleEvent(StrikeTraitsContext strike)
        {
            if (strike.Attacker != owner || (strike.Weapon ?? WeaponAttackCalculator.ResolveWeapon(owner)).WeaponDef.Category != WeaponCategory.Unarmed) return;
            strike.AdditionalTraits.Add("cold-iron"); strike.AdditionalTraits.Add("silver");
        }
    }
}

/// <summary>Nature's Edge: a foe in difficult terrain is off-guard to the ranger.</summary>
public sealed class RangersNaturesEdge : CharacterFeature, IUnconditionalOffGuardSource
{
    public RangersNaturesEdge()
    {
        FeatureId = "natures-edge"; DisplayName = "Nature's Edge"; Category = FeatureCategory.ClassFeature; LevelRequirement = 9;
        Description = "Enemies in difficult terrain are off-guard to you.";
    }

    public bool MakesTargetOffGuard(ICharacter target, ICharacter attacker)
        => target != null && attacker != null && target.TeamId != attacker.TeamId && target.AltitudeFeet == 0
            && EncounterRuntime.Of(attacker)?.MovementPolicy.Grid is { } grid
            && CreatureSizeHelper.GetOccupiedTiles(target.GridPosition, target.TileWidth).Any(square => grid.GetTile(square) is { EffectiveMovementCost: > 1 });
}
