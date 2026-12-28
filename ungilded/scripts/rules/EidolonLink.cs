using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.CompilerServices;
using System.Threading.Tasks;
using Ungilded.Combat;
using Ungilded.Presets;
using PF2e.ActionSystem;
using PF2e.Actions;
using PF2e.Companions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.RuleEvents.Contexts;
using PF2e.TurnManagement;
using PF2e.Grid;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>Encounter-owned manifestation: grid placement and host actions over the Core eidolon companion
/// (<see cref="Companion"/>), which shares HP, actions and MAP and ticks the eidolon's conditions on Hilde's turn.
/// The eidolon unmanifests when Hilde is reduced to 0 HP or dies, and Manifest Eidolon brings it back
/// (Impossible Magic pg. 64).</summary>
public sealed partial class EidolonLink : IDisposable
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
        Owner=owner; _grid=grid; Eidolon=PresetCharacters.BuildStoneEidolon(owner);
        var stride=new StrideAction();
        stride.Traits.AddTrait(new TraitDefinition { TraitId=EidolonTraitId });
        _movement=new MovementActions(grid,new BattleEventEmitter(runner),stride);
        Companion=CompanionRules.For(Eidolon) ?? CompanionRules.Bind(owner,Eidolon,CompanionProfile.Eidolon());
        _turns=runner.Runtime?.World.Turns ?? EncounterRuntime.Of(owner)?.World.Turns;
        if (_turns != null) Companion.Attach(_turns);
        var spot=FreeSquare(3) ?? throw new InvalidOperationException("No legal tile for Hilde's eidolon.");
        grid.PlaceCreature(Eidolon,spot);
        Companion.Ended+=OnCompanionEnded;
        Links.Remove(owner); Links.Add(owner,this);
        ShareRunes();
        _events=(runner.Runtime ?? EncounterRuntime.Of(owner))?.Events;
        if (_events != null) _events.ActionCommitted+=OnActionCommitted;
    }

    private PF2e.Vector2Int? FreeSquare(int maxRadius) => FreeSquares(maxRadius) is { Count: > 0 } squares ? squares[0] : null;

    /// <summary>Every open square within <paramref name="maxRadius"/> of the summoner, nearest first.</summary>
    private List<PF2e.Vector2Int> FreeSquares(int maxRadius)
    {
        var squares=new List<PF2e.Vector2Int>();
        var origin=Owner.GridPosition;
        for (int radius=1;radius<=maxRadius;radius++)
            for (int dx=-radius;dx<=radius;dx++)
                for (int dy=-radius;dy<=radius;dy++)
                {
                    var pos=origin+new PF2e.Vector2Int(dx,dy);
                    if (_grid.CanCreatureFit(pos,1) && _grid.GetGroundOccupant(pos)==null) squares.Add(pos);
                }
        return squares;
    }

    private void OnCompanionEnded(Companion companion, CompanionEndReason reason)
    {
        Owner.Actions?.RemoveActionPool(ArrivalPoolId);
        EndTandem();
        EndSurge();
        _grid.RemoveCreature(Eidolon);
        Unmanifested?.Invoke(this);
    }

    /// <summary>Why Manifest Eidolon cannot be used now, or null.</summary>
    public string? ManifestBlockedReason()
    {
        if (_disposed) return "The eidolon is gone.";
        if (IsManifested) return null;
        if (Owner.Health?.IsAlive != true || Owner.Health.CurrentHP <= 0) return $"{Owner.Name} has 0 HP.";
        if (FreeSquare(1)==null) return $"No open space next to {Owner.Name}.";
        return null;
    }

    public bool CanManifest => ManifestBlockedReason()==null;

    /// <summary>Whether Manifest Eidolon goes ahead, and the square the eidolon appears in: the player's pick, or the first
    /// free one for everyone else. A manifested eidolon has no square, because the action sends it away.</summary>
    public async Task<(bool Goes, PF2e.Vector2Int? Square)> PickManifestSquare(EncounterRuntime runtime)
    {
        if (!CanManifest) return (false,null);
        if (IsManifested) return (true,null);
        var squares=FreeSquares(1);
        var square=squares.Count==1 || !runtime.Choices.AnswersDestination ? squares[0] : await runtime.Choices.RequestDestination(Owner,Owner,squares);
        return (square != null,square);
    }

    /// <summary>Manifest Eidolon: a manifested eidolon leaves. Otherwise it appears in <paramref name="square"/> and can then
    /// take a single action: a one-action pool that only the eidolon can spend, gone at the end of the turn.</summary>
    public bool Manifest(PF2e.Vector2Int? square = null)
    {
        if (!CanManifest) return false;
        if (IsManifested) return Companion.Dismiss();
        var spot=square is { } picked && _grid.CanCreatureFit(picked,1) ? picked : FreeSquare(1);
        if (spot == null) return false;
        _grid.PlaceCreature(Eidolon,spot.Value);
        if (_turns != null)
        {
            Companion.Attach(_turns);
            EncounterCompanions.Register(_turns,Eidolon);
        }
        Owner.Actions?.AddActionPool(new ActionPool(ArrivalPoolId,"Eidolon",1,priority:10)
        {
            ExpiresAtEndOfTurn=true, RemoveWhenEmpty=true, MostActionsPerActivity=1, CustomRestriction=EidolonActs,
        });
        Manifested?.Invoke(this);
        return true;
    }

    public bool CanStrike(ICharacter? target) => CanAct && (target==null ||
        ReachRules.IsWithinReach(Eidolon,target,Reach));
    /// <summary>Squares its attacks reach: a Large or Huge evolution reaches farther.</summary>
    private int Reach => WeaponRangeRules.RangeTiles(Eidolon,_jab);
    /// <summary>Act Together with an eidolon Strike as the eidolon's part: once per round, in reach.</summary>
    public bool CanActTogether(ICharacter? target) => Companion.CanActTogether && CanStrike(target);
    /// <summary>Spend this round's Act Together. The caller pays the cost (<see cref="ActTogetherAction.PairCost"/>).</summary>
    public bool UseActTogether() => Companion.UseActTogether();
    private readonly WeaponInstance _jab = new(PresetCharacters.EidolonAttack("Stone jab",6,DamageType.Bludgeoning,TraitIds.Agile,TraitIds.Finesse));
    /// <summary>The stone fist as Advanced Weaponry's versatile slashing lets it strike.</summary>
    private readonly WeaponInstance _slash = new(PresetCharacters.EidolonAttack("Stone fist",8,DamageType.Slashing));

    /// <param name="action">Its id picks the attack: the jab, the slash, or the stone fist.</param>
    public Task<ActionExecutionResult> Strike(ICharacter target,BaseAction action,Action<AttackRollContext>? modifyAttack=null)
        => !CanStrike(target) || target == null
            ? Task.FromResult(ActionExecutionResult.Rejected)
            : StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteRequest(Eidolon,target,new StrikeRequest { Source=action,
                Weapon=action.ActionId switch { "eidolon-jab"=>_jab, "advanced-weaponry"=>_slash, _=>null }, ModifyAttackRoll=modifyAttack },onComplete:done));

    private const int ChargeBonusTiles = 4;
    /// <summary>Every square Beast's Charge can end in: in reach of the foe within two Strides, those that earn the bonus first.
    /// Empty when no such square is free or the foe is already in reach.</summary>
    public IReadOnlyList<(PF2e.Vector2Int Square,bool Bonus)> ChargeSquares(ICharacter target)
    {
        if (!CanAct || ReachRules.IsWithinReach(Eidolon,target,Reach)) return Array.Empty<(PF2e.Vector2Int,bool)>();
        var request=MovementActions.BuildRequest(Eidolon,MovementActions.SpeedInTiles(Eidolon)*2);
        return Pathfinder.FindReachableTiles(_grid,request)
            .Where(entry=>entry.Value.Cost>0 && _grid.CanCreatureFit(entry.Key,Eidolon.TileWidth,ignore:Eidolon)
                && ReachRules.IsWithinReach(entry.Key,Eidolon.TileWidth,target.GridPosition,target.TileWidth,Reach,0))
            .Select(entry=>(Square:entry.Key,Bonus:IsStraightCharge(Pathfinder.FindPath(_grid,Eidolon.GridPosition,entry.Key,request)),entry.Value.Cost))
            .OrderByDescending(end=>end.Bonus).ThenBy(end=>end.Cost)
            .Select(end=>(end.Square,end.Bonus)).ToList();
    }

    public (PF2e.Vector2Int Square,bool Bonus)? ChargeSquare(ICharacter target) => ChargeSquares(target) is { Count: > 0 } ends ? ends[0] : null;

    /// <summary>The square the player ends the charge in, or the best one for everyone else. Null when the player backs out.</summary>
    public async Task<PF2e.Vector2Int?> PickChargeSquare(EncounterRuntime runtime,ICharacter target)
    {
        var squares=ChargeSquares(target).Select(end=>end.Square).ToList();
        if (squares.Count==0) return null;
        return squares.Count==1 || !runtime.Choices.AnswersDestination ? squares[0] : await runtime.Choices.RequestDestination(Owner,target,squares);
    }

    /// <summary>At least 20 feet from the start with every step on the line between start and end.</summary>
    private bool IsStraightCharge(IReadOnlyList<PF2e.Vector2Int>? path)
    {
        if (path == null || path.Count < 2) return false;
        var (start,end)=(path[0],path[^1]);
        int steps=Math.Max(Math.Abs(end.x-start.x),Math.Abs(end.y-start.y));
        if (path.Count-1 != steps || AreaCalculator.GetPF2eDistance(start,Eidolon.TileWidth,end,Eidolon.TileWidth) < ChargeBonusTiles) return false;
        for (int i=1;i<steps;i++)
            if (2*Math.Abs((path[i].x-start.x)*steps-(end.x-start.x)*i) > steps || 2*Math.Abs((path[i].y-start.y)*steps-(end.y-start.y)*i) > steps) return false;
        return true;
    }

    /// <summary>Beast's Charge: Stride twice, then Strike, with +1 circumstance to attack after 20 feet in a straight line.</summary>
    public async Task<ActionExecutionResult> Charge(ICharacter target,BaseAction action,PF2e.Vector2Int square)
    {
        var ends=ChargeSquares(target).Where(option=>option.Square==square).ToList();
        if (ends.Count==0) return ActionExecutionResult.Rejected;
        var end=ends[0];
        if (await _movement.ExecuteCharge(Eidolon,end.Square) != ActionExecutionResult.Completed || !CanAct) return ActionExecutionResult.Disrupted;
        return await Strike(target,action,end.Bonus ? roll => roll.Modifiers.Add(ModifierType.Circumstance,1,action.ActionName) : null);
    }
    public async Task<ActionExecutionResult> Advance(ICharacter target)
    {
        if (!CanAct || target == null) return ActionExecutionResult.Rejected;
        var reachable=Pathfinder.FindReachableTiles(_grid,MovementActions.BuildRequest(Eidolon,MovementActions.SpeedInTiles(Eidolon)));
        var candidates=reachable.Keys.Where(p=>_grid.CanCreatureFit(p,1,ignore:Eidolon));
        int Distance(PF2e.Vector2Int p) => Math.Max(Math.Abs(p.x-target.GridPosition.x),Math.Abs(p.y-target.GridPosition.y));
        var destination=candidates.OrderBy(Distance).FirstOrDefault(Eidolon.GridPosition);
        return await _movement.ExecuteStride(Eidolon,destination);
    }
    public void Dispose()
    {
        if (_disposed) return;
        _disposed=true;
        if (For(Owner)==this) Links.Remove(Owner);
        Companion.Ended-=OnCompanionEnded;
        if (_events != null) _events.ActionCommitted-=OnActionCommitted;
        EndTandem();
        EndSurge();
        Owner.Actions?.RemoveActionPool(ArrivalPoolId);
        Companion.Dispose();
        _grid.RemoveCreature(Eidolon);
    }
}
