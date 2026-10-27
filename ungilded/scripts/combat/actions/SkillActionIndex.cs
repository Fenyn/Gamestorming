using System;
using System.Collections.Generic;
using PF2e.Actions;

namespace Ungilded.Combat;

/// <summary>Validated action metadata. Legacy Core actions without an ID resolve by type;
/// configurable actions provide their own ID. Display names never identify an action.</summary>
internal sealed class SkillActionIndex
{
    private readonly Dictionary<string, SkillActionDefinition> _byId = new(StringComparer.Ordinal);
    private readonly Dictionary<Type, string> _legacyTypes = new();

    internal SkillActionIndex(IEnumerable<SkillActionDefinition> definitions)
    {
        foreach (var definition in definitions)
        {
            if (string.IsNullOrWhiteSpace(definition.Id))
                throw new InvalidOperationException("An action catalog entry has no ID.");
            if (!_byId.TryAdd(definition.Id, definition))
                throw new InvalidOperationException($"Duplicate action catalog ID '{definition.Id}'.");
            if (definition.Mode is SkillExecutionMode.Tile or SkillExecutionMode.ChargeTile
                && definition.RangeTiles == null)
                throw new InvalidOperationException($"Action '{definition.Id}' has no targeting range.");
            if (definition.Mode == SkillExecutionMode.MoveTile && (definition.MoveTiles == null || definition.MoveTo == null))
                throw new InvalidOperationException($"Action '{definition.Id}' has no move rules.");

            var prototype = definition.Factory()
                ?? throw new InvalidOperationException($"Action '{definition.Id}' has no factory result.");
            if (!string.IsNullOrEmpty(prototype.ActionId) && prototype.ActionId != definition.Id)
                throw new InvalidOperationException($"Action '{definition.Id}' creates '{prototype.ActionId}'.");

            // Inspect construction metadata once. Queries never invoke the factory.
            var legacyType = definition.LegacyActionType
                ?? (string.IsNullOrEmpty(prototype.ActionId) ? prototype.GetType() : null);
            if (legacyType == null) continue;
            if (!legacyType.IsAssignableFrom(prototype.GetType()))
                throw new InvalidOperationException($"Action '{definition.Id}' has an incompatible legacy type.");
            if (!_legacyTypes.TryAdd(legacyType, definition.Id))
                throw new InvalidOperationException($"Action type '{legacyType.Name}' needs an explicit ID because it has multiple catalog entries.");
        }
    }

    internal SkillActionDefinition? Get(string id)
        => id != null && _byId.TryGetValue(id, out var definition) ? definition : null;

    internal string? IdFor(BaseAction action)
    {
        if (!string.IsNullOrEmpty(action.ActionId))
            return _byId.ContainsKey(action.ActionId) ? action.ActionId : null;
        for (Type? type = action.GetType(); type != null; type = type.BaseType)
            if (_legacyTypes.TryGetValue(type, out var id)) return id;
        return null;
    }
}
