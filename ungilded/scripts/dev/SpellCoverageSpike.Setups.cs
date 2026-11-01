using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Grid;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.StrikeMods;
using PF2e.Utilities;
using Ungilded.Combat;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>Per-spell preconditions: a target in the state the spell needs, staged items, and prior casts.</summary>
public partial class SpellCoverageSpike
{
    private sealed class Arena
    {
        public required PF2eCharacter Caster, Ally, Enemy;
        public required BattleGrid Grid;
        public required EngineEncounterScope Scope;
        public required PlayerActionExecutor Executor;
        public required SpellCastAction Definition;
        /// <summary>The creature to aim at instead of the default pick.</summary>
        public ICharacter? Target;
        /// <summary>Cast at these creatures through the host's multi-target pick, then through Core if the host refuses.</summary>
        public List<ICharacter>? CoreTargets;
        /// <summary>An extra outcome this spike's observer cannot see (an item's HP).</summary>
        public Func<string?>? Probe;
        /// <summary>The slot rank to spend instead of the lowest free one.</summary>
        public int? SlotRank;
        /// <summary>The d20 to force for the cast's own roll (a counteract check) when the defense rule sets none.</summary>
        public int? D20;
        /// <summary>Damage dice to force for the cast.</summary>
        public int[]? Dice;
        /// <summary>Slots and Focus Points before the attempt that counted, when a path tries more than once.</summary>
        public (int Slots, int Focus)? CostBaseline;
        /// <summary>Slots spent by an additional printed cost, beyond the spell's ordinary casting cost.</summary>
        public int ExpectedAdditionalSlotCost;
    }

    /// <summary>Spells that need a Flick carrying a shield.</summary>
    private static readonly HashSet<string> ShieldCasters = new() { "dancing-shield" };

    private static readonly Dictionary<string, Func<Arena, Task>> Setups = new()
    {
        ["elemental-counter"] = a =>
        {
            AddSpell(a.Caster, "hydraulic-push");
            a.ExpectedAdditionalSlotCost = 1;
            a.D20 = 20;
            return Task.CompletedTask;
        },
        ["earthbind"] = a => { a.Enemy.AltitudeFeet = 20; return Task.CompletedTask; },
        ["swear-oath"] = a =>
        {
            var choices = ReadyRules.Choices(a.Scope.Runtime);
            choices.SelectTrigger = _ => Task.FromResult<ReadyTriggerKind?>(ReadyTriggerKind.EnemyActs);
            choices.QualifiesForEdict = (_, _) => Task.FromResult(true);
            a.Probe = () => ReadyRules.HasReadiedAction(a.Caster) && a.Scope.Turns.CurrentTurn?.Character != a.Caster
                ? "readied native action and ended the casting turn" : null;
            return Task.CompletedTask;
        },
        ["stabilize"] = a =>
        {
            a.Ally.Health.SetCurrentHP(0);
            a.Ally.Conditions.AddCondition(ConditionDatabase.Instance.GetCondition(Condition.Dying), 1);
            a.Target = a.Ally;
            return Task.CompletedTask;
        },
        ["sacred-beasts"] = a => { a.Caster.BuildChoices.Deity = Ungilded.Data.PresetDeities.Aveline; return Task.CompletedTask; },
        ["hippocampus-retreat"] = a => { Flood(a, 4); return Task.CompletedTask; },
        ["instant-armor"] = a =>
        {
            var armor = PF2e.Import.GameDataLoader.FindEquipment("leather-armor")?.ToArmorDefinition();
            if (armor != null) a.Caster.Equipment.EquipArmor(armor);
            return Task.CompletedTask;
        },
        ["lock-item"] = a => { a.Target = a.Ally; return Task.CompletedTask; },
        ["magnetic-attraction"] = a => { a.D20 = 20; return Task.CompletedTask; },
        ["animal-vision"] = a => { a.Target = a.Enemy; a.D20 = 1; return Task.CompletedTask; },
        ["shatter"] = a =>
        {
            var item = new WeaponInstance(new WeaponDefinition { ItemId = "spike-club", ItemName = "Spike club" });
            ((IItemTargetSpell)a.Definition).TargetItem = item;
            a.Dice = new[] { 10, 10, 10 };
            int before = item.Durability?.CurrentHP ?? -1;
            a.Probe = () => (item.Durability?.CurrentHP ?? -1) != before ? $"object hp {before} -> {item.Durability?.CurrentHP}" : null;
            return Task.CompletedTask;
        },
        ["mending"] = a =>
        {
            var weapon = a.Caster.Equipment.MainHandWeapon;
            ObjectDamage.Damage(weapon, 4, 100);
            int before = weapon.Durability?.CurrentHP ?? -1;
            a.SlotRank = 3;
            a.Probe = () => (weapon.Durability?.CurrentHP ?? -1) != before ? $"object hp {before} -> {weapon.Durability?.CurrentHP}" : null;
            return Task.CompletedTask;
        },
        ["share-lore"] = a => { a.Caster.Skills.SetSpecificLore("Sewer Lore", ProficiencyLevel.Trained); return Task.CompletedTask; },
        ["liberating-command"] = a =>
        {
            a.Ally.Conditions.AddCondition(ConditionDatabase.Instance.Grabbed, 0, 0, a.Enemy);
            a.Target = a.Ally;
            a.D20 = 20;
            return Task.CompletedTask;
        },
        ["forbidding-ward"] = a => { a.CoreTargets = new List<ICharacter> { a.Ally, a.Enemy }; return Task.CompletedTask; },
        ["clear-mind"] = a => Precast(a, "fear", a.Ally, 20),
        ["sound-body"] = a => Precast(a, "enfeeble", a.Ally, 20),
        ["sure-footing"] = a => Precast(a, "paralyze", a.Ally, 20),
        ["dispel-magic"] = a => Precast(a, "enfeeble", a.Ally, 20),
        ["cleanse-affliction"] = a => Precast(a, "spider-sting", a.Ally, 20),
        ["final-sacrifice"] = async a =>
        {
            var before = a.Scope.Registry.All.ToHashSet();
            var summon = AddSpell(a.Caster, "summon-animal");
            await a.Executor.ExecuteCast(a.Caster, summon.SpellId, -1, null);
            a.Target = a.Scope.Registry.All.FirstOrDefault(c => !before.Contains(c));
        },
    };

    private static void Flood(Arena a, int radius)
    {
        var origin = a.Caster.GridPosition;
        for (int x = origin.x - radius; x <= origin.x + radius; x++)
        for (int y = origin.y - radius; y <= origin.y + radius; y++)
            if (a.Grid.GetTile(new PF2eVec(x, y)) is { } tile) tile.Water = true;
    }

    private static SpellCastAction AddSpell(PF2eCharacter caster, string id)
    {
        var spell = SpellCatalog.Create(id);
        spell.CastingSource = caster.Spellcasting.Sources[0];
        if (spell.Spell.IsCantrip) caster.Spellcasting.Cantrips.Add(spell);
        else caster.Spellcasting.LeveledSpells.Add(spell);
        return spell;
    }

    /// <summary>The caster lands a harmful spell on its own ally (seen as a foe for the cast), so a
    /// counteract spell has a magical effect to remove.</summary>
    private static async Task Precast(Arena a, string id, PF2eCharacter target, int d20)
    {
        var spell = AddSpell(a.Caster, id);
        a.Target = target;
        a.D20 = d20;
        int team = target.TeamId;
        target.TeamId = 2;
        try
        {
            a.Scope.Runtime.Random.ClearAllOverrides();
            a.Scope.Runtime.Random.EnqueueD20(1, 1, 1, 1);
            await spell.CreateExecution().ExecuteWithResultAsync(a.Caster, target);
        }
        finally
        {
            target.TeamId = team;
            a.Scope.Runtime.Random.ClearAllOverrides();
            a.Caster.Spellcasting.LeveledSpells.Remove(spell);
            a.Caster.Actions.RefillActions();
        }
    }
}
