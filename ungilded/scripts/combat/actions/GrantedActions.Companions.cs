using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Companions;
using PF2e.Core;
using PF2e.Spellcasting.Zones.Light;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Companion and spell-light offers. Command a Minion and Command an Animal give a familiar, summon
/// or mount its actions; the player then directs it with the normal Move and Strike commands until
/// its actions run out or "Back to" returns the menu. A Light's Sustain moves one orb.
/// </summary>
internal sealed partial class GrantedActions
{
    /// <summary>The creature the player now directs, or null to hand the menu back to the turn's owner.</summary>
    internal Action<ICharacter?>? ControlChanged { get; set; }

    private static readonly string[] CommandIds = { CommandCompanionAction.CommandMinionId, CommandCompanionAction.CommandAnimalId };

    private IEnumerable<Offer> CompanionOffers(ICharacter actor)
    {
        if (CompanionRules.For(actor) is { Master: { } master } own && (own.Profile.CommandActionId != null || own.Profile.ShareActionBudget) && !own.HasEnded)
        {
            yield return new Offer($"{Prefix}release:{actor.UniqueId}", $"Back to {master.Name}", new DirectCompanionAction(master.Name), Targeting.Self)
            {
                Group = ActionMenuGroup.Skills, Pinned = true, Quiet = true,
                Run = (_, _) => { ControlChanged?.Invoke(null); return Task.FromResult(ActionExecutionResult.Completed); },
            };
        }

        if (CompanionRules.For(actor) is { HasEnded: false } familiar)
            foreach (var extra in familiar.ExtraActions)
                yield return new Offer($"{Prefix}familiar:{extra.ActionId}", extra.ActionName, extra, Targeting.Self)
                {
                    Group = ActionMenuGroup.Skills, Pinned = true, Description = extra.Description ?? "",
                    Blocked = () => extra.CanPerform(actor) ? null : FamiliarBlock(actor, extra),
                    Run = (_, _) => extra.ExecuteWithResultAsync(actor),
                };

        if (Ungilded.Rules.EidolonLink.For(actor) is { CanAct: true, Eidolon: var eidolon }) yield return DirectOffer(eidolon);

        var views = CompanionQuery.ForMaster(actor).Where(v => OnBoard(v.Creature)).ToList();
        foreach (var id in CommandIds)
        {
            var handled = views.Where(v => v.CommandAction?.ActionId == id).ToList();
            if (handled.Count == 0) continue;
            var command = handled[0].CommandAction;
            yield return new Offer($"{Prefix}command:{id}", command.ActionName, command, Targeting.Creature)
            {
                Group = ActionMenuGroup.Skills, Pinned = true,
                Description = command.Description ?? "",
                TargetOk = target => Commandable(actor, id, target),
                Blocked = () => views.Any(v => Commandable(actor, id, v.Creature)) ? null
                    : handled[0].CommandBlockedReason ?? "No creature can take a command",
                Run = async (target, _) =>
                {
                    if (target == null) return ActionExecutionResult.Rejected;
                    var result = await command.ExecuteWithResultAsync(actor, target);
                    if (result == ActionExecutionResult.Completed && (target.Actions?.TotalActionsRemaining ?? 0) > 0)
                        ControlChanged?.Invoke(target);
                    return result;
                },
            };
        }

        foreach (var view in views)
        {
            if (view.CommandAction == null || !view.Commanded || view.ActionsRemaining <= 0) continue;
            yield return DirectOffer(view.Creature);
        }
    }

    private static string FamiliarBlock(ICharacter familiar, BaseAction action)
    {
        if ((familiar.Actions?.TotalActionsRemaining ?? 0) < action.ActionCostCount) return "Not enough actions";
        if (familiar.CooldownTracker?.HasUsesRemaining(action.CooldownKey, action.UsesPerEncounter, action.UsesPerDay) == false) return "Used today";
        return action is RestorativeFamiliarAction ? "Not in its master's space" : "Focus pool is full";
    }

    /// <summary>Hands the menu to a creature the actor directs.</summary>
    private Offer DirectOffer(ICharacter creature) => new($"{Prefix}direct:{creature.UniqueId}", creature.Name, new DirectCompanionAction(creature.Name), Targeting.Self)
    {
        Group = ActionMenuGroup.Skills, Pinned = true, Quiet = true,
        Run = (_, _) => { ControlChanged?.Invoke(creature); return Task.FromResult(ActionExecutionResult.Completed); },
    };

    private static bool Commandable(ICharacter master, string id, ICharacter target)
        => CompanionQuery.ForMaster(master).Any(v => v.Creature == target && v.CanCommand && v.CommandAction?.ActionId == id);

    private bool OnBoard(ICharacter? creature)
        => creature?.Health?.IsAlive == true && _grid.GetTile(creature.GridPosition) != null;

    /// <summary>Sustain Light, once per light the actor made with the Light cantrip.</summary>
    private IEnumerable<Offer> LightOffers(ICharacter actor)
    {
        var lights = SpellLights.Of(actor, "light");
        for (int i = 0; i < lights.Count; i++)
        {
            var sustain = new SustainLightAction(lights[i]);
            yield return new Offer($"{Prefix}sustain-light:{i}", sustain.ActionName, sustain, Targeting.Tile)
            {
                Description = sustain.Description ?? "",
                Tiles = () => LightTiles(sustain),
                Blocked = () => Validation(sustain, actor),
                Run = (_, area) =>
                {
                    if (area == null) return Task.FromResult(ActionExecutionResult.Rejected);
                    var carrier = area.AffectedCharacters.FirstOrDefault(c => c.TeamId == actor.TeamId);
                    return Task.FromResult(sustain.Move(actor, area.Origin, carrier));
                },
            };
        }
    }

    private IEnumerable<PF2eVec> LightTiles(SustainLightAction sustain)
    {
        int reach = SpellLights.LightMoveFeet / PF2eRules.FeetPerTile;
        var from = sustain.Light.Position;
        for (int dx = -reach; dx <= reach; dx++)
            for (int dy = -reach; dy <= reach; dy++)
            {
                var tile = new PF2eVec(from.x + dx, from.y + dy);
                if (tile != from && sustain.InReach(tile)) yield return tile;
            }
    }
}
