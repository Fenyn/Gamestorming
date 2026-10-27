using System.Collections.Generic;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;

namespace Ungilded.Rules;

/// <summary>Unleash Psyche damage: while the psyche is unleashed, the Psychic's spells without a duration
/// gain a status bonus to initial damage equal to double the spell's rank, once per creature.</summary>
public sealed class UnleashPsycheFeature : CharacterFeature
{
    private sealed class Handler(ICharacter owner) : IRuleEventHandler<SpellFormulaContext>
    {
        public void HandleEvent(SpellFormulaContext ctx)
        {
            if (ctx.Caster != owner || ctx.Damage == null || ctx.SpellRank <= 0) return;
            if (WayfarerFeature.State(owner).PsycheTurns <= 0) return;
            var duration = ctx.SourceSpell?.Spell?.Duration ?? SpellDuration.Instantaneous;
            if (duration != SpellDuration.Instantaneous) return;
            ctx.DamageModifiers.Add(ModifierType.Status, 2 * ctx.SpellRank);
        }
    }

    private readonly Dictionary<int, Handler> _handlers = new();

    public UnleashPsycheFeature()
    {
        FeatureId = "unleash-psyche-damage";
        DisplayName = "Unleash Psyche";
        Category = FeatureCategory.ClassFeature;
        LevelRequirement = 1;
        Description = "While your psyche is unleashed, your spells without a duration gain a status bonus to damage equal to double the spell's rank.";
    }

    public override void OnGranted(ICharacter character, RuleEventBus bus)
    {
        if (bus == null || _handlers.ContainsKey(character.UniqueId)) return;
        var handler = new Handler(character);
        _handlers[character.UniqueId] = handler;
        bus.Subscribe<SpellFormulaContext>(handler, RuleEventPriority.Bonus);
    }

    public override void OnRevoked(ICharacter character, RuleEventBus bus)
    {
        if (!_handlers.TryGetValue(character.UniqueId, out var handler)) return;
        bus?.Unsubscribe<SpellFormulaContext>(handler);
        _handlers.Remove(character.UniqueId);
    }
}
