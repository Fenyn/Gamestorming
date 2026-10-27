using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Companions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting.Counteract;
using PF2e.Spellcasting.Effects;
using PF2e.Spellcasting.Exploration;
using PF2e.Spellcasting.Forms;
using PF2e.Spellcasting.Illusions;
using PF2e.Spellcasting.Summoning;
using PF2e.Spellcasting.Summoning.Extra;
using PF2e.Spellcasting.Sustain;
using PF2e.Spellcasting.Walls;
using PF2e.Spellcasting.Zones;
using PF2e.Spellcasting.Zones.Light;

namespace Ungilded.Dev;

/// <summary>Collects what a cast changed: creature state diffs plus the spell lanes' own events.</summary>
public partial class SpellCoverageSpike
{
    private sealed class Observer : IDisposable
    {
        private readonly List<ICharacter> _units;
        private readonly ICharacter _caster;
        private readonly Dictionary<ICharacter, string[]> _before = new();
        private readonly int _zoneVersion, _wallVersion, _registryCount, _active, _records, _sustained;
        private readonly CombatantRegistry _registry;
        private readonly List<string> _events = new();
        private readonly List<Action> _unhook = new();

        public Observer(ICharacter caster, List<ICharacter> units, CombatantRegistry registry)
        {
            _caster = caster;
            _units = units;
            _registry = registry;
            foreach (var unit in units) _before[unit] = State(unit);
            _zoneVersion = SpellZoneRegistry.Current?.Version ?? 0;
            _wallVersion = SpellWallRegistry.Current?.Version ?? 0;
            _registryCount = registry.All.Count;
            _active = ActiveSpell.Of(caster).Count;
            _records = ExplorationSpells.Of(caster).Count;
            _sustained = caster.Spellcasting?.SustainedSpells?.ActiveCount ?? 0;

            Hook<SpellEffectInstance>(h => SpellEffects.OnEffectApplied += h, h => SpellEffects.OnEffectApplied -= h, e => $"effect {e.Definition?.Id}");
            Hook<ExplorationRecord>(h => ExplorationSpells.RecordAdded += h, h => ExplorationSpells.RecordAdded -= h, r => $"exploration record {r.SpellId}");
            Hook<ExplorationMessage>(h => ExplorationSpells.MessageSent += h, h => ExplorationSpells.MessageSent -= h, _ => "message");
            Hook<MagicDetectionResult>(h => MagicDetection.Detected += h, h => MagicDetection.Detected -= h, _ => "detection");
            Hook<ICharacter>(h => PolymorphForms.Changed += h, h => PolymorphForms.Changed -= h, c => $"form on {c?.Name}");
            Hook<ICharacter>(h => InvisibilityRules.Changed += h, h => InvisibilityRules.Changed -= h, c => $"visibility of {c?.Name}");
            Hook<SpellLight>(h => SpellLights.Changed += h, h => SpellLights.Changed -= h, _ => "light");
            Hook<CounteractOutcome>(h => Counteract.Attempted += h, h => Counteract.Attempted -= h, _ => "counteract");
            Hook2<ActiveSpell, Companion>(h => SummonSpellBehavior.Summoned += h, h => SummonSpellBehavior.Summoned -= h, (_, c) => "summon");
            Hook2<ActiveSpell, Companion>(h => ExtraMinions.Appeared += h, h => ExtraMinions.Appeared -= h, (_, c) => "minion");
            Hook2<ActiveSpell, SpellContext>(h => SpellFollowUp.Resolved += h, h => SpellFollowUp.Resolved -= h, (_, _) => "follow-up");
            Action illusions = () => _events.Add("illusory object");
            IllusoryObjects.Changed += illusions;
            _unhook.Add(() => IllusoryObjects.Changed -= illusions);
            foreach (var unit in units)
            {
                var name = unit.Name;
                Action<PF2e.Conditions.StatType> modifiers = stat => _events.Add($"modifier {stat} on {name}");
                unit.Modifiers.OnModifiersChanged += modifiers;
                var stack = unit.Modifiers;
                _unhook.Add(() => stack.OnModifiersChanged -= modifiers);
            }
        }

        private void Hook<T>(Action<Action<T>> add, Action<Action<T>> remove, Func<T, string> label)
        {
            Action<T> handler = value => _events.Add(label(value));
            add(handler);
            _unhook.Add(() => remove(handler));
        }

        private void Hook2<T1, T2>(Action<Action<T1, T2>> add, Action<Action<T1, T2>> remove, Func<T1, T2, string> label)
        {
            Action<T1, T2> handler = (a, b) => _events.Add(label(a, b));
            add(handler);
            _unhook.Add(() => remove(handler));
        }

        private static string[] State(ICharacter c) => new[]
        {
            $"hp {c.Health.CurrentHP}", $"temp hp {c.Health.TempHP}", $"tile {c.GridPosition.x},{c.GridPosition.y}",
            $"altitude {c.AltitudeFeet}",
            "conditions " + string.Join(",", c.Conditions.GetAllConditions().Select(i => $"{i.Definition?.DisplayName}{i.Value}").OrderBy(s => s)),
            $"effects {SpellEffects.On(c).Count}", $"flat checks {c.Conditions.ActionFlatChecks.Count}",
            $"granted actions {c.Features?.GetAllGrantedActions().Count ?? 0}",
            $"afflictions {string.Join(",", PF2e.Spellcasting.Afflictions.AfflictionRules.Active(c).Select(s => s.Stage))}",
            $"compulsions {PF2e.Spellcasting.Compulsion.CompulsionRules.Of(c).Count}",
            "equipment " + string.Join(",", new object?[] { c.Equipment?.MainHandWeapon, c.Equipment?.OffHandWeapon, c.Equipment?.WornArmor,
                c.Equipment?.EquippedShield }.Select(i => i == null ? 0 : System.Runtime.CompilerServices.RuntimeHelpers.GetHashCode(i)))
                + $" carried {c.Equipment?.CarriedItems.Count ?? 0}",
        };

        /// <summary>Every observed change, empty when the cast changed nothing this spike can see.</summary>
        public List<string> Changes()
        {
            var changes = new List<string>();
            foreach (var unit in _units)
            {
                var after = State(unit);
                var before = _before[unit];
                for (int i = 0; i < after.Length; i++)
                    if (after[i] != before[i]) changes.Add($"{unit.Name}: {before[i]} -> {after[i]}");
            }
            if ((SpellZoneRegistry.Current?.Version ?? 0) != _zoneVersion) changes.Add("zone");
            if ((SpellWallRegistry.Current?.Version ?? 0) != _wallVersion) changes.Add("wall or object");
            if (_registry.All.Count != _registryCount) changes.Add($"combatants {_registryCount} -> {_registry.All.Count}");
            if (ActiveSpell.Of(_caster).Count != _active) changes.Add("lasting spell");
            if (ExplorationSpells.Of(_caster).Count != _records) changes.Add("exploration record");
            if ((_caster.Spellcasting?.SustainedSpells?.ActiveCount ?? 0) != _sustained) changes.Add("sustained spell");
            changes.AddRange(_events.Distinct());
            return changes;
        }

        public void Dispose()
        {
            foreach (var undo in _unhook) undo();
            _unhook.Clear();
        }
    }
}
