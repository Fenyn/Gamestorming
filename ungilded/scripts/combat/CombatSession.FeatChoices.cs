using System;
using System.Threading.Tasks;
using System.Collections.Generic;
using System.Linq;
using PF2e.Equipment;
using PF2e.Actions;
using PF2e.Core;

namespace Ungilded.Combat;

public sealed partial class CombatSession
{
    private async Task<string> ChooseRogueOption(ICharacter actor, string purpose, IReadOnlyList<string> options)
    {
        if (options.Count == 0) return null!;
        if (options.Count == 1 || !IsPlayerControlled(actor) || ReactionPromptHandler == null) return options[0];
        int index = await ChooseFromList(actor, null, purpose, options);
        return index >= 0 ? options[index] : null!;
    }
    /// <summary>The engine asks inside the hit, so the answer lands as tracked work before the action ends. Skip applies nothing.</summary>
    private void ChooseDebilitation(ICharacter attacker, ICharacter target, List<PF2e.Data.DebilitationOption> options,
        PF2e.Data.DebilitationType defaultType, Action<PF2e.Data.DebilitationType> apply)
    {
        if (!IsPlayerControlled(attacker) || ReactionPromptHandler == null) { apply(defaultType); return; }
        Runtime.Lifetime.Track(Ask());

        async Task Ask()
        {
            int index = await ChooseFromList(attacker, target, "Debilitating Strike", options.Select(option => option.Label).ToList());
            if (index >= 0) apply(options[index].Type);
        }
    }
    private async Task<ItemInstance> ChooseRogueItem(ICharacter owner, ICharacter target, string purpose, IReadOnlyList<ItemInstance> items)
    {
        if (items.Count == 0) return null!;
        if (items.Count == 1 || !IsPlayerControlled(owner) || ReactionPromptHandler == null) return items[0];
        var labels = new List<string>();
        foreach (var item in items) labels.Add(item.ItemName);
        int index = await ChooseFromList(owner, target, purpose, labels);
        return index >= 0 ? items[index] : null!;
    }

    /// <summary>One list prompt: the player picks an option or skips. The index, or -1 on Skip. A
    /// handler that accepts without a pick (a headless yes) takes the first option.</summary>
    private async Task<int> ChooseFromList(ICharacter actor, ICharacter? source, string purpose, IReadOnlyList<string> labels)
    {
        var view = new ReactionPromptView
        {
            ReactorName = actor.Name, ReactorId = actor.UniqueId, SourceId = source?.UniqueId,
            ReactionName = purpose, Title = purpose, Options = labels,
        };
        if (!await ReactionPromptHandler!(view)) return -1;
        return view.Choice.Index >= 0 && view.Choice.Index < labels.Count ? view.Choice.Index : 0;
    }
    private async Task<PF2e.Data.MovementMode?> ChooseFeatMovementMode(ICharacter owner, IReadOnlyList<PF2e.Data.MovementMode> modes)
    {
        if (modes.Count == 0) return null;
        if (!IsPlayerControlled(owner) || ReactionPromptHandler == null) return modes[0];
        foreach (var mode in modes)
            if (await ReactionPromptHandler(new ReactionPromptView
            {
                ReactorName = owner.Name, ReactorId = owner.UniqueId, ReactionName = "Movement type",
                Title = mode.ToString(), Description = "Movement type", AcceptLabel = "Choose",
            })) return mode;
        return null;
    }
    private async Task<WeaponLoadout> ChooseFeatLoadout(ICharacter owner, IReadOnlyList<WeaponLoadout> choices)
    {
        if (choices.Count == 0 || !IsPlayerControlled(owner) || ReactionPromptHandler == null) return null!;
        foreach (var choice in choices)
        {
            bool selected = await ReactionPromptHandler(new ReactionPromptView
            {
                ReactorName = owner.Name, ReactorId = owner.UniqueId, ReactionName = "Lightning Swap",
                Title = choice.DisplayName, Description = "Choose carried equipment", AcceptLabel = "Equip",
            });
            if (selected) return choice;
        }
        return null!;
    }
    private async Task<WeaponInstance> ChooseFeatWeapon(ICharacter owner, string purpose, IReadOnlyList<WeaponInstance> weapons)
    {
        if (weapons.Count == 0) return null!;
        if (weapons.Count == 1 || !IsPlayerControlled(owner) || ReactionPromptHandler == null) return weapons[0];
        foreach (var weapon in weapons)
        {
            var forecast = WeaponForecast(owner, purpose, weapon);
            bool selected = await ReactionPromptHandler(new ReactionPromptView
            {
                ReactorName = owner.Name, ReactorId = owner.UniqueId, ReactionName = purpose,
                SourceId = forecast != null ? PlayerActions.Skills.Choosing?.Target?.UniqueId : null,
                Title = weapon.ItemName, Description = forecast?.Hover ?? purpose, AcceptLabel = "Choose",
                Figures = forecast == null ? System.Array.Empty<FigureView>() : WeaponFigures(forecast),
                Trigger = forecast == null ? "" : WeaponModifiers(forecast),
            });
            if (selected) return weapon;
        }
        return null!;
    }

    /// <summary>The forecast of the running command's Strike with <paramref name="weapon"/>, from the square the
    /// player picked for it, or null when the prompt is not for that Strike.</summary>
    internal Forecast? WeaponForecast(ICharacter owner, string purpose, WeaponInstance weapon)
    {
        var choice = PlayerActions?.Skills.Choosing;
        if (choice?.Target == null || !ReferenceEquals(choice.Actor, owner) || choice.Action.ActionName != purpose
            || choice.Action is not IOpeningStrike) return null;
        return ForecastBuilder.Ability(owner, choice.Target, choice.Action, choice.Destination ?? owner.GridPosition, weapon);
    }

    /// <summary>The prompt's two figures: the hit chance (or the attack bonus against an unknown AC) and the damage.</summary>
    private static FigureView[] WeaponFigures(Forecast forecast) => ForecastFigures.Lead(forecast).ToArray();

    /// <summary>Every attack, AC and damage modifier of the forecast on one line.</summary>
    private static string WeaponModifiers(Forecast forecast) => ForecastFigures.ModifierLine(forecast);
    private Task<bool> DecideFeatEffect(ICharacter owner, ICharacter target, string name, string description)
    {
        if (!IsPlayerControlled(owner) || _autoReactions.Contains(owner) || ReactionPromptHandler == null) return Task.FromResult(true);
        return ReactionPromptHandler(new ReactionPromptView
        {
            ReactorName = owner.Name, ReactorId = owner.UniqueId, SourceId = target?.UniqueId ?? owner.UniqueId,
            ReactionName = name, Title = $"Use {name}?", Description = description,
        });
    }
    private Task<bool> DecideAggressiveBlockMove(ICharacter blocker, ICharacter opponent)
    {
        if (!IsPlayerControlled(opponent) || ReactionPromptHandler == null) return Task.FromResult(false);
        return ReactionPromptHandler(new ReactionPromptView
        {
            ReactorName = opponent.Name, ReactorId = opponent.UniqueId, SourceId = blocker.UniqueId,
            ReactionName = "Aggressive Block", Title = "Choose movement?", AcceptLabel = "Be moved",
            Description = $"Accept to let {blocker.Name} move you 5 feet. Decline to become off-guard until {blocker.Name}'s next turn.",
        });
    }
    /// <summary>A monster marches into the hero. Autobattle and everyone the player doesn't control keep Core's own answer.</summary>
    private Task<bool> DecideBarTheWay(ICharacter creature, ICharacter monster, BaseAction march, bool likely)
    {
        if (!IsPlayerControlled(creature) || _autoReactions.Contains(creature) || ReactionPromptHandler == null) return Task.FromResult(likely);
        return ReactionPromptHandler(new ReactionPromptView
        {
            ReactorName = creature.Name, ReactorId = creature.UniqueId, SourceId = monster.UniqueId,
            ReactionName = march.ActionName, Title = "Bar the way?", AcceptLabel = "Bar",
            Trigger = $"{monster.Name} marches at {creature.Name}.",
            Description = $"Fortitude save. On a success {monster.Name} stops. Any result but a critical success deals the damage of its fist. If you skip, it pushes {creature.Name} back.",
        });
    }
    /// <summary>Whether the hero takes the fixed Assurance result. Autobattle keeps Core's own answer.</summary>
    private Task<bool> DecideAssurance(ICharacter actor, ICharacter target, PF2e.Data.Skill skill, int result, bool likely)
    {
        if (!IsPlayerControlled(actor) || _autoReactions.Contains(actor) || ReactionPromptHandler == null) return Task.FromResult(likely);
        return ReactionPromptHandler(new ReactionPromptView
        {
            ReactorName = actor.Name, ReactorId = actor.UniqueId, SourceId = target?.UniqueId ?? actor.UniqueId,
            ReactionName = "Assurance", Title = $"{skill} check", AcceptLabel = $"Take {result}", Description = $"Take {result}, or roll.",
        });
    }
    private Task<bool> DecideTripWeaponRelease(ICharacter actor, PF2e.Equipment.WeaponInstance weapon)
    {
        if (!IsPlayerControlled(actor) || ReactionPromptHandler == null) return Task.FromResult(false);
        return ReactionPromptHandler(new ReactionPromptView
        {
            ReactorName = actor.Name, ReactorId = actor.UniqueId, ReactionName = "Release weapon",
            Title = $"Release {weapon.ItemName}?", AcceptLabel = "Release",
            Description = "Drop the weapon to turn this Trip's critical failure into a failure and avoid falling prone.",
        });
    }
    private Task<bool> DecideFeatFollowUp(ICharacter actor, ICharacter target, BaseAction action)
    {
        if (!IsPlayerControlled(actor) || _autoReactions.Contains(actor) || ReactionPromptHandler == null)
            return Task.FromResult(true);
        return ReactionPromptHandler(new ReactionPromptView
        {
            ReactorName = actor.Name, ReactorId = actor.UniqueId, SourceId = target.UniqueId,
            ReactionName = action.ActionName, Title = $"{action.ActionName} {target.Name}?",
            AcceptLabel = action.ActionName,
            Description = "Attempt Athletics against Reflex DC at your current multiple attack penalty. A critical failure makes you prone.",
        });
    }
}
