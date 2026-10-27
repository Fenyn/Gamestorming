using System;
using System.Collections;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using Ungilded.Data;
using PF2e.Actions;
using PF2e.Spellcasting;

namespace Ungilded.Dev;

public partial class SpellOutcomeSpike
{
    private static readonly HashSet<string> RankDefinitionFields = new() { "SpellLevel", "DamageFormula", "HealingFormula", "CostVariants" };
    private static readonly HashSet<string> RankVariantFields = new() { "DamageFormula", "HealingFormula" };
    private static readonly HashSet<string> RankActionFields = new() { "SpellId", "ActionName", "Spell", "ActionId" };

    private void CheckRankProjection()
    {
        var presets = PresetSpells.Canonical();
        Check("preset spells are registered", presets.Count > 0);
        int projected = 0;
        var differences = new List<string>();
        foreach (var source in presets)
        {
            int level = source.Spell.SpellLevel;
            foreach (int rank in new[] { level + 1, Math.Min(10, level + 3) })
            {
                if (rank == level) continue;
                var ranked = PresetSpells.AtRank(source, rank);
                projected++;
                var before = differences.Count;
                CompareFields(source.Spell, ranked.Spell, RankDefinitionFields, source.SpellId + " definition", differences);
                CompareFields(source, ranked, RankActionFields, source.SpellId + " action", differences);
                if (!Equal(source.Spell.GetEffectiveDamage(rank), ranked.Spell.DamageFormula)
                    || !Equal(source.Spell.GetEffectiveHealing(rank), ranked.Spell.HealingFormula)
                    || ranked.Spell.SpellLevel != rank)
                    differences.Add($"{source.SpellId} rank {rank}: rank-dependent fields are wrong");
                var sourceVariants = source.Spell.CostVariants ?? new();
                var rankedVariants = ranked.Spell.CostVariants ?? new();
                if (sourceVariants.Count != rankedVariants.Count)
                    differences.Add($"{source.SpellId} rank {rank}: variant count differs");
                else
                    for (int i = 0; i < sourceVariants.Count; i++)
                    {
                        CompareFields(sourceVariants[i], rankedVariants[i], RankVariantFields, $"{source.SpellId} variant {i}", differences);
                        if (!Equal(sourceVariants[i].GetEffectiveDamage(source.Spell, rank), rankedVariants[i].DamageFormula)
                            || !Equal(sourceVariants[i].GetEffectiveHealing(source.Spell, rank), rankedVariants[i].HealingFormula))
                            differences.Add($"{source.SpellId} variant {i}: rank-dependent fields are wrong");
                    }
                if (ReferenceEquals(ranked.Spell, source.Spell)
                    || (source.Spell.CostVariants != null && ReferenceEquals(ranked.Spell.CostVariants, source.Spell.CostVariants)))
                    differences.Add($"{source.SpellId} rank {rank}: shares the source definition");
                if (differences.Count > before) break;
            }
        }
        foreach (var line in differences.Take(10)) Godot.GD.Print("  rank difference: " + line);
        Check($"rank variants of {presets.Count} preset spells match their source field by field ({projected} projected)",
            projected > 0 && differences.Count == 0);

        var heal = PresetSpells.Get(PresetSpells.HealId);
        if (heal != null)
        {
            var broken = new SpellDefinition { Identity = heal.Spell.Identity, IsDivineFontSpell = !heal.Spell.IsDivineFontSpell };
            var found = new List<string>();
            CompareFields(heal.Spell, broken, RankDefinitionFields, "heal", found);
            Check("field comparison reports a dropped metadata field", found.Any(f => f.Contains("IsDivineFontSpell")));
        }
    }

    private static void CompareFields(object source, object ranked, HashSet<string> excluded, string label, List<string> differences)
    {
        foreach (var (name, read) in Members(source.GetType()))
        {
            if (excluded.Contains(name)) continue;
            if (!Equal(read(source), read(ranked))) differences.Add($"{label}: {name} differs");
        }
    }

    private static IEnumerable<(string Name, Func<object, object?> Read)> Members(Type type)
    {
        foreach (var f in type.GetFields(BindingFlags.Public | BindingFlags.Instance))
            yield return (f.Name, o => f.GetValue(o));
        foreach (var p in type.GetProperties(BindingFlags.Public | BindingFlags.Instance))
            if (p.CanRead && p.GetIndexParameters().Length == 0 && p.CanWrite)
                yield return (p.Name, o => p.GetValue(o));
    }

    private static bool Equal(object? a, object? b)
    {
        if (ReferenceEquals(a, b)) return true;
        if (a == null || b == null) return false;
        var type = a.GetType();
        if (type != b.GetType()) return false;
        if (type.IsPrimitive || type.IsEnum || a is string || a is decimal) return a.Equals(b);
        if (a is IEnumerable ea && b is IEnumerable eb)
        {
            var la = ea.Cast<object?>().ToList();
            var lb = eb.Cast<object?>().ToList();
            return la.Count == lb.Count && la.Zip(lb).All(p => Equal(p.First, p.Second));
        }
        if (type.Namespace != null && type.Namespace.StartsWith("System")) return a.Equals(b);
        foreach (var (_, read) in Members(type))
            if (!Equal(read(a), read(b))) return false;
        return true;
    }
}
