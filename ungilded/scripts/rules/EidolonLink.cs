using System;
using System.Linq;
using System.Runtime.CompilerServices;
using System.Threading.Tasks;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2e.ActionSystem;
using PF2e.Actions;
using PF2e.Companions;
using PF2e.Core;
using PF2e.TurnManagement;
using PF2e.Grid;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>Encounter-owned manifestation: grid placement and host actions over the Core eidolon companion
/// (<see cref="Companion"/>), which shares HP, actions and MAP and ticks the eidolon's conditions on Hilde's turn.
/// The eidolon unmanifests when Hilde is reduced to 0 HP or dies, and Manifest Eidolon brings it back
/// (Impossible Magic pg. 64).</summary>
public sealed class EidolonLink : IDisposable
{
    /// <summary>Trait on the eidolon's own actions, so the arrival action pool accepts only them.</summary>
    public const string EidolonTraitId = "eidolon";
    public const string ArrivalPoolId = "Eidolon-Arrival";

    private static readonly ConditionalWeakTable<ICharacter, EidolonLink> Links = new();
    public static EidolonLink? For(ICharacter owner) => Links.TryGetValue(owner,out var link) ? link : null;
    public ICharacter Owner { get; }
    public PF2eCharacter Eidolon { get; }
    public Companion Companion { get; }
    private readonly BattleGrid _grid;
    private readonly MovementActions _movement;
    private readonly TurnManager? _turns;
    private bool _disposed;

    /// <summary>Raised after the eidolon leaves the board.</summary>
    public event Action<EidolonLink>? Unmanifested;
    /// <summary>Raised after Manifest Eidolon places the eidolon again.</summary>
    public event Action<EidolonLink>? Manifested;

    public bool IsManifested => !Companion.HasEnded;
    public bool CanAct => IsManifested && Owner.Health.IsAlive && Owner.Conditions?.HasCondition(PF2e.Conditions.Condition.Unconscious) != true;

    public EidolonLink(PF2eCharacter owner, BattleGrid grid, BattleRunner runner)
    {
        Owner=owner; _grid=grid; Eidolon=PresetCharacters.BuildEarthEidolon(owner);
        var stride=new StrideAction();
        stride.Traits.AddTrait(new TraitDefinition { TraitId=EidolonTraitId });
        _movement=new MovementActions(grid,new BattleEventEmitter(runner),stride);
        Companion=CompanionRules.For(Eidolon) ?? CompanionRules.Bind(owner,Eidolon,PresetCharacters.EidolonProfile());
        _turns=runner.Runtime?.World.Turns ?? EncounterRuntime.Of(owner)?.World.Turns;
        if (_turns != null) Companion.Attach(_turns);
        var spot=FreeSquare(3) ?? throw new InvalidOperationException("No legal tile for Hilde's earth eidolon.");
        grid.PlaceCreature(Eidolon,spot);
        Companion.Ended+=OnCompanionEnded;
        Links.Remove(owner); Links.Add(owner,this);
    }

    private PF2e.Vector2Int? FreeSquare(int maxRadius)
    {
        var origin=Owner.GridPosition;
        for (int radius=1;radius<=maxRadius;radius++)
            for (int dx=-radius;dx<=radius;dx++)
                for (int dy=-radius;dy<=radius;dy++)
                {
                    var pos=origin+new PF2e.Vector2Int(dx,dy);
                    if (_grid.CanCreatureFit(pos,1) && _grid.GetGroundOccupant(pos)==null) return pos;
                }
        return null;
    }

    private void OnCompanionEnded(Companion companion, CompanionEndReason reason)
    {
        Owner.Actions?.RemoveActionPool(ArrivalPoolId);
        _grid.RemoveCreature(Eidolon);
        Unmanifested?.Invoke(this);
    }

    /// <summary>Why Manifest Eidolon cannot be used now, or null.</summary>
    public string? ManifestBlockedReason()
    {
        if (_disposed) return "The eidolon is gone.";
        if (IsManifested) return "The eidolon is already manifested.";
        if (Owner.Health?.IsAlive != true || Owner.Health.CurrentHP <= 0) return $"{Owner.Name} has 0 HP.";
        if (FreeSquare(1)==null) return $"No open space next to {Owner.Name}.";
        return null;
    }

    public bool CanManifest => ManifestBlockedReason()==null;

    /// <summary>The eidolon appears in an open space next to Hilde and can then take a single action:
    /// a one-action pool that only the eidolon's own actions can spend, gone at the end of the turn.</summary>
    public bool Manifest()
    {
        if (!CanManifest) return false;
        _grid.PlaceCreature(Eidolon,FreeSquare(1)!.Value);
        if (_turns != null)
        {
            Companion.Attach(_turns);
            EncounterCompanions.Register(_turns,Eidolon);
        }
        Owner.Actions?.AddActionPool(new ActionPool(ArrivalPoolId,"Eidolon",1,priority:10)
        {
            ExpiresAtEndOfTurn=true, RemoveWhenEmpty=true,
            CustomRestriction=traits => traits?.HasTraitById(EidolonTraitId)==true,
        });
        Manifested?.Invoke(this);
        return true;
    }

    public bool CanStrike(ICharacter? target) => CanAct && (target==null ||
        FlankingCalculator.IsWithinReach(Eidolon.GridPosition,1,target.GridPosition,target.TileWidth,1));
    /// <summary>Act Together with an eidolon Strike as the eidolon's part: once per round, in reach.</summary>
    public bool CanActTogether(ICharacter? target) => Companion.CanActTogether && CanStrike(target);
    /// <summary>Spend this round's Act Together. The caller pays the cost (<see cref="ActTogetherAction.PairCost"/>).</summary>
    public bool UseActTogether() => Companion.UseActTogether();
    public Task<ActionExecutionResult> Strike(ICharacter target,BaseAction action)
        => !CanStrike(target) || target == null
            ? Task.FromResult(ActionExecutionResult.Rejected)
            : StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(Eidolon,target,action,onComplete:done));
    public async Task<ActionExecutionResult> Advance(ICharacter target)
    {
        if (!CanAct || target == null) return ActionExecutionResult.Rejected;
        var reachable=Pathfinder.FindReachableTiles(_grid,MovementActions.BuildRequest(Eidolon,MovementActions.SpeedInTiles(Eidolon)));
        var candidates=reachable.Keys.Where(p=>_grid.CanCreatureFit(p,1,ignore:Eidolon));
        int Distance(PF2e.Vector2Int p) => Math.Max(Math.Abs(p.x-target.GridPosition.x),Math.Abs(p.y-target.GridPosition.y));
        var destination=candidates.OrderBy(Distance).FirstOrDefault(Eidolon.GridPosition);
        return await _movement.ExecuteStride(Eidolon,destination);
    }
    private int _surgeUntil;
    public void Tick() { if (WayfarerFeature.State(Owner).Turns>=_surgeUntil) Eidolon.Modifiers.RemoveModifier(_surge); }
    private readonly Guid _surge = Guid.NewGuid();
    public void Surge()
    {
        _surgeUntil=WayfarerFeature.State(Owner).Turns+10;
        Eidolon.Modifiers.RemoveModifier(_surge);
        Eidolon.Modifiers.AddModifier(new PF2e.Conditions.ConditionModifier { Source="Evolution Surge",SourceInstanceId=_surge,
            TargetStat=PF2e.Conditions.StatType.Speed,Type=PF2e.Conditions.ModifierType.Status,Value=20 });
    }
    public void Dispose()
    {
        if (_disposed) return;
        _disposed=true;
        if (For(Owner)==this) Links.Remove(Owner);
        Companion.Ended-=OnCompanionEnded;
        Owner.Actions?.RemoveActionPool(ArrivalPoolId);
        Companion.Dispose();
        _grid.RemoveCreature(Eidolon);
    }
}
