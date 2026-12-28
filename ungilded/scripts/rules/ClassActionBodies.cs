using System;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;

namespace Ungilded.Rules;

/// <summary>What a class action does once <see cref="ClassAction"/> has paid for it.</summary>
internal delegate Task<ActionExecutionResult> ClassActionBody(EncounterRuntime runtime);

/// <summary>The class actions that live in their own class's file, by action id.</summary>
internal static class ClassActionBodies
{
    internal static bool Has(string id) => id is "lay-on-hands" or "shields-of-the-spirit" or "amped-message" or "calculate-threats" or "flurry-of-blows"
        or "exploit-vulnerability" or "chalice" or "cornucopia" or ForbiddenThought.Id or ForbiddenThought.Amped or ContagiousIdea.Id or ContagiousIdea.Amped;

    /// <summary>Asks for what the action still needs before it costs anything. Null when the player backs out.</summary>
    internal static async Task<ClassActionBody?> Choose(ClassAction action, EncounterRuntime runtime, ICharacter actor, ICharacter target)
    {
        switch (action.Spec.Id)
        {
            case "lay-on-hands":
                if (action.Option != ChampionFeats.Mercy) return owner => ChampionActions.LayOnHands(owner, actor, target, action);
                if (await ChampionFeats.PickAffliction(runtime, actor, target) is not { } affliction) return null;
                return owner => ChampionActions.LayOnHands(owner, actor, target, action, affliction);
            case "shields-of-the-spirit":
                if (action.Option != ChampionFeats.Security) return owner => Done(() => ChampionActions.ShieldsOfTheSpirit(owner, actor));
                var allies = ChampionActions.Shieldable(actor);
                if ((allies.Count == 1 ? allies[0] : await runtime.Choices.RequestTarget(actor, allies)) is not { } companion) return null;
                return owner => Done(() => ChampionActions.ShieldsOfTheSpirit(owner, actor, companion));
            case "calculate-threats": return _ => Done(() => PsychicActions.CalculateThreats(actor));
            case "amped-message": return await PsychicActions.ChooseMessage(runtime, actor, target, action.Option);
            case ForbiddenThought.Id or ForbiddenThought.Amped: return await ForbiddenThought.Choose(action, runtime, actor, target);
            case ContagiousIdea.Id or ContagiousIdea.Amped: return await ContagiousIdea.Choose(action, runtime, actor, target);
            case "flurry-of-blows": return owner => MonkActions.Flurry(owner, actor, target, action);
            case "exploit-vulnerability": return owner => ThaumaturgeActions.Exploit(owner, actor, target, action);
            case "chalice": return _ => Done(() => ThaumaturgeActions.Drink(actor, target, action.Option));
            case "cornucopia": return _ => Done(() => DruidFood.Fill(actor));
            default: throw new InvalidOperationException($"No class action body for {action.Spec.Id}.");
        }
    }

    private static Task<ActionExecutionResult> Done(Action effect)
    {
        effect();
        return Task.FromResult(ActionExecutionResult.Completed);
    }
}
