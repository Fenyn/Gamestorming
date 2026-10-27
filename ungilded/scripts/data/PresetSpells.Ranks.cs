using System;
using System.Collections.Generic;
using System.Reflection;
using PF2e.Actions;
using PF2e.Data;
using PF2e.Spellcasting;

namespace Ungilded.Data;

public static partial class PresetSpells
{
    private static readonly MethodInfo _memberwiseClone =
        typeof(object).GetMethod("MemberwiseClone", BindingFlags.Instance | BindingFlags.NonPublic)!;

    // Prepared casters need distinct, immutable preparations at each rank. Never change a shared
    // spell's rank to fill a slot: another character may be casting that same canonical spell.
    // The action copy comes from Core (CreatePreparation) and the definition copy from a
    // member-wise clone, so a field added later is carried over without an edit here.
    public static SpellCastAction AtRank(SpellCastAction original, int rank)
    {
        if (rank == original.Spell.SpellLevel) return original;
        string id = $"{original.SpellId}-rank-{rank}";
        if (_byId.TryGetValue(id, out var found)) return found;
        var spell = original.CreatePreparation();
        spell.SpellId = id;
        spell.ActionName = $"{original.ActionName} (rank {rank})";
        if (!string.IsNullOrWhiteSpace(original.ActionId)) spell.ActionId = id;
        spell.Spell = DefinitionAtRank(original.Spell, rank);
        _byId[id] = spell;
        var db = SpellDatabase.Instance;
        db.Spells.Add(spell);
        SpellDatabase.Instance = db;
        return spell;
    }

    /// <summary>Copy a definition for another rank. Only the rank and the formulas that depend on it change.</summary>
    internal static SpellDefinition DefinitionAtRank(SpellDefinition source, int rank)
    {
        var definition = ShallowCopy(source);
        definition.SpellLevel = rank;
        definition.DamageFormula = source.GetEffectiveDamage(rank);
        definition.HealingFormula = source.GetEffectiveHealing(rank);
        definition.Traditions = new(source.Traditions);
        if (source.CostVariants == null) return definition;
        definition.CostVariants = new();
        foreach (var v in source.CostVariants)
        {
            var variant = ShallowCopy(v);
            variant.HealingFormula = v.GetEffectiveHealing(source, rank);
            variant.DamageFormula = v.GetEffectiveDamage(source, rank);
            definition.CostVariants.Add(variant);
        }
        return definition;
    }

    private static T ShallowCopy<T>(T value) where T : class => (T)_memberwiseClone.Invoke(value, null)!;
}
