using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>What an eidolon gains by itself: weapon specialization from 7th level (Impossible Magic, Eidolon Symbiosis).</summary>
public sealed class EidolonFeature : CharacterFeature, IRuleEventHandler<DamageRollContext>
{
    private const int SpecializationLevel = 7;
    private ICharacter? _owner;

    public EidolonFeature(ICharacter summoner)
    {
        // The summoner's list keeps the Strikes as shortcuts; here they stand under the eidolon's own commands.
        GrantedActions = summoner.Features.GetAllGrantedActions().OfType<ClassAction>()
            .Where(action => action.Spec.PlayerListed && action.Spec.Id != "eidolon-strike" && action.Traits.HasTraitById(EidolonLink.EidolonTraitId))
            .Select(action => (BaseAction)new ClassAction(action.Spec)).ToList();
        FeatureId = "beast-eidolon"; DisplayName = "Beast eidolon"; Category = FeatureCategory.ClassFeature; LevelRequirement = 1;
        Description = "Hilde's bonded companion";
    }

    public override void OnGranted(ICharacter character, RuleEventBus bus)
    {
        _owner = character;
        bus.Subscribe<DamageRollContext>(this, RuleEventPriority.Bonus);
    }

    public override void OnRevoked(ICharacter character, RuleEventBus bus)
    {
        bus.Unsubscribe<DamageRollContext>(this);
        _owner = null;
    }

    public void HandleEvent(DamageRollContext ctx)
    {
        if (_owner != null && ctx.Attacker == _owner && _owner.StatProvider.Level >= SpecializationLevel)
            ctx.BonusDamage.Add(new BonusDamage { Source = "Weapon specialization", FlatBonus = 2, Type = DamageType.Untyped, DoublesOnCrit = true });
    }
}

/// <summary>Primal Roar: one Intimidation roll against the Will DC of each enemy that can hear it, as Demoralize, with no
/// penalty for a language they do not share.</summary>
public sealed class PrimalRoar : DemoralizeAction
{
    /// <summary>A roar carries over any board.</summary>
    private const int BoardTiles = 200;

    public PrimalRoar() { ActionId = "primal-roar"; ActionName = "Primal Roar"; RangeTiles = BoardTiles; }

    protected override int GetCircumstancePenalty(ICharacter actor, ICharacter target) => 0;

    public async Task ResolveAsync(EncounterRuntime runtime, ICharacter eidolon)
    {
        var enemies = runtime.World.Registry.All.Where(c => c.TeamId != eidolon.TeamId && CanResolveSubordinateCheck(eidolon, c)).ToList();
        if (enemies.Count == 0) return;
        SharedD20 = runtime.Random.RollD20();
        foreach (var enemy in enemies)
            if (enemy.Health?.IsAlive == true) await ResolveSkillActionAsync(eidolon, enemy);
    }
}
