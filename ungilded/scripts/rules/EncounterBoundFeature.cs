using System;
using PF2e.Core;
using PF2e.RuleEvents;

namespace Ungilded.Rules;

/// <summary>A host reaction feature that runs under the runtime its <see cref="ReactionManager"/> hands it.</summary>
public abstract class EncounterBoundFeature : CharacterFeature, IEncounterBound
{
    /// <summary>Set by the reaction manager before each Execute.</summary>
    public EncounterRuntime? Runtime { get; set; }

    /// <summary>The manager's runtime, else the encounter that registered <paramref name="reactor"/>.</summary>
    protected EncounterRuntime Owner(ICharacter reactor) => Runtime ?? EncounterRuntime.Of(reactor)
        ?? throw new InvalidOperationException($"{DisplayName ?? GetType().Name} runs only inside an encounter runtime.");
}
