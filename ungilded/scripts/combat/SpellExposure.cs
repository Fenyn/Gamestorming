using System;
using System.Threading.Tasks;
using Ungilded.Rules;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;

namespace Ungilded.Combat;

/// <summary>Notes when a spell damages an Oracle, for the curse. This observer never calls the damage continuation;
/// ReactionManager remains the single damage-delivery owner.</summary>
public sealed class SpellExposure : IDisposable
{
    private readonly EncounterReactions _reactions;
    private readonly EncounterEvents _events;
    private ICharacter? _caster;
    private bool _disposed;

    /// <param name="runtime">The encounter whose reactions and event channel this observer subscribes to.</param>
    public SpellExposure(EncounterRuntime runtime)
    {
        ArgumentNullException.ThrowIfNull(runtime);
        _reactions = runtime.Reactions;
        _events = runtime.Events;
        _reactions.OnDamageReactionCheck += ObserveDamage;
        _events.SpellCasted += Begin;
        _events.SpellResolved += End;
    }

    private void Begin(ICharacter caster) => _caster = caster;

    private Task ObserveDamage(ICharacter source, ICharacter target, DamageResult damage, Action applyDamage)
    {
        if (!_disposed && _caster != null && source == _caster && WayfarerFeature.Find(target)?.Class == "Oracle")
            WayfarerFeature.State(target).ExposedToSpell = true;
        return Task.CompletedTask;
    }

    private void End(SpellCompletionEvent completed)
    {
        if (completed.Caster == _caster) _caster = null;
    }

    public void Dispose()
    {
        _disposed = true;
        _reactions.OnDamageReactionCheck -= ObserveDamage;
        _events.SpellCasted -= Begin;
        _events.SpellResolved -= End;
        _caster = null;
    }
}
