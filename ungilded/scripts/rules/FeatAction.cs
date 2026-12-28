using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Presets;

namespace Ungilded.Rules;

/// <summary>An action a class feat gives. The rows stand in <see cref="FeatActions.All"/>.</summary>
internal sealed record FeatActionSpec(string Id, string Name, int Cost, string Description)
{
    /// <summary>The feat that gives it, when its id differs.</summary>
    public string? Feat { get; init; }
    public string[] Traits { get; init; } = [];
    /// <summary>How far the target may be, in squares. Null when the action has no target.</summary>
    public Func<ICharacter, int>? Reach { get; init; }
    /// <summary>What must hold besides the cost and the distance. The target is null while the player has not chosen one.</summary>
    public Func<ICharacter, ICharacter?, bool> Allowed { get; init; } = (_, _) => true;
    public Func<ICharacter, IReadOnlyList<ActionOption>> Options { get; init; } = _ => [];
    /// <summary>Asks for what the action still needs before it costs anything. Null when the player backs out.</summary>
    public required Func<FeatAction, EncounterRuntime, ICharacter, ICharacter, Task<ClassActionBody?>> Choose { get; init; }
    /// <summary>The first Strike, for the forecast.</summary>
    public Func<FeatAction, ICharacter, ICharacter, StrikeRequest?>? Strike { get; init; }
    public int UsesPerDay { get; init; }
    public int UsesPerEncounter { get; init; }
    public Func<ICharacter, string> Badge { get; init; } = _ => "";
    /// <summary>When an autobattling hero uses it.</summary>
    public Func<ICharacter, bool> Autobattle { get; init; } = _ => true;
}

public sealed class FeatAction : BaseAction, IOpeningStrike, IOptionedAction
{
    internal FeatActionSpec Spec { get; }
    public override bool SupportsExplicitExecutionResults => true;
    public string? Option { get; private init; }
    public IReadOnlyList<ActionOption> Options(ICharacter actor) => Spec.Options(actor);
    public BaseAction With(string key) => new FeatAction(Spec) { Option = key, Runtime = Runtime };
    public StrikeRequest? OpeningStrike(ICharacter actor, ICharacter target) => Spec.Strike?.Invoke(this, actor, target);

    internal FeatAction(FeatActionSpec spec)
    {
        Spec = spec; ActionId = spec.Id; ActionName = spec.Name; Description = spec.Description;
        ActionCostCount = spec.Cost; IsFreeAction = spec.Cost == 0;
        RequiresTarget = spec.Reach != null; TargetMode = TargetMode.Enemies;
        UsesPerDay = spec.UsesPerDay; UsesPerEncounter = spec.UsesPerEncounter;
        Traits = new TraitCollection(spec.Traits.Select(id => new TraitDefinition { TraitId = id, DisplayName = char.ToUpperInvariant(id[0]) + id[1..] }).ToArray());
    }

    public override bool CanPerform(ICharacter actor, ICharacter target = null!)
    {
        if (actor == null || !RosterFeats.Has(actor, Spec.Feat ?? Spec.Id) || !base.CanPerform(actor, target)) return false;
        if (Spec.Traits.Contains(TraitIds.Flourish) && actor.Combat?.UsedFlourishThisTurn == true) return false;
        if (target != null && Spec.Reach != null && (target.TeamId == actor.TeamId || target.Health?.IsAlive != true
            || !ReachRules.IsWithinReach(actor, target, Spec.Reach(actor)) || !CoverHelper.HasLineOfEffectBetween(actor, target))) return false;
        return Spec.Allowed(actor, target);
    }

    public override void Execute(ICharacter actor, ICharacter target = null!) => RequireRuntime(actor).Lifetime.Track(ExecuteAsync(actor, target));

    public override async Task ExecuteAsync(ICharacter actor, ICharacter target = null!) => await ExecuteWithResultAsync(actor, target);

    public override async Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter actor, ICharacter target = null!)
    {
        if (!CanPerform(actor, target) || RequiresTarget && target == null) return ActionExecutionResult.Rejected;
        var runtime = RequireRuntime(actor);
        if (Option == null && Options(actor) is { Count: > 0 } options)
        {
            string? pick = options.Count == 1 ? options[0].Name
                : await runtime.Choices.RequestOption(actor, ActionName, options.Select(option => option.Name).ToList());
            return options.FirstOrDefault(option => option.Name == pick) is { } chosen
                ? await With(chosen.Key).ExecuteWithResultAsync(actor, target) : ActionExecutionResult.Rejected;
        }
        if (await Spec.Choose(this, runtime, actor, target) is not { } body || !CanPerform(actor, target)) return ActionExecutionResult.Rejected;
        var commitment = CommitCost(actor);
        if (commitment == ActionCommitResult.Rejected) return ActionExecutionResult.Rejected;
        if (commitment == ActionCommitResult.Disrupted) return ActionExecutionResult.Disrupted;
        if (Spec.Traits.Contains(TraitIds.Flourish)) actor.Combat.MarkFlourishUsed();
        if (!await CheckManipulateReactionAsync(actor)) return ActionExecutionResult.Disrupted;
        runtime.Events.Log($"{actor.Name}: {ActionName}");
        var result = await body(runtime);
        return result == ActionExecutionResult.Rejected ? ActionExecutionResult.Disrupted : result;
    }
}

internal static class FeatActions
{
    internal static readonly IReadOnlyList<FeatActionSpec> All =
        [.. ChampionFeats.Actions, .. MonkStances.Actions, .. RangerFeats.Actions, .. SwashbucklerFeats.Actions, .. ThaumaturgeFeats.Actions, IntensifyVulnerability.Spec, NoCauseForAlarm.Spec];

    internal static FeatActionSpec? Find(string id) => All.FirstOrDefault(spec => spec.Id == id);

    internal static BaseAction Create(string id) => new FeatAction(Find(id) ?? throw new ArgumentOutOfRangeException(nameof(id), id, "No feat action."));

    /// <summary>For an action that needs nothing more from the player.</summary>
    internal static Task<ClassActionBody?> Ready(Action effect) => Ready(_ => { effect(); return Task.FromResult(ActionExecutionResult.Completed); });

    internal static Task<ClassActionBody?> Ready(ClassActionBody body) => Task.FromResult<ClassActionBody?>(body);

    internal static int MeleeReach(ICharacter actor) => WeaponAttackCalculator.ResolveWeapon(actor) is { IsMelee: true } weapon ? WeaponRangeRules.RangeTiles(actor, weapon) : 0;
}
