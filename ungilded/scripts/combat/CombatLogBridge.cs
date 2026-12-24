using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.UI;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;

namespace Ungilded.Combat;

/// <summary>Encounter-owned subscriptions; supplements engine text with presentation outcomes.</summary>
internal sealed partial class CombatLogBridge : IDisposable
{
    private readonly CombatLogPanel _panel;
    private readonly HashSet<ICharacter> _units = new();
    private readonly IReadOnlyList<ICharacter> _enemies;
    private readonly EncounterEvents _events;
    private readonly ICreatureKnowledgeProvider? _knowledge;
    private readonly Func<int> _round;
    private readonly Func<ICharacter, Texture2D?> _face;
    private bool _disposed;

    /// <summary>An attack title named its target, before the roll line arrives, so the board can
    /// label the target while the roll row shows.</summary>
    internal event Action<ICharacter>? AttackTargetNamed;

    /// <summary>A target's save against a spell, with the damage it led to. The engine keeps no die for it.</summary>
    internal event Action<CombatRoll, string, RollDamage?>? SpellSaved;

    /// <param name="events">The session runtime's event channel.</param>
    /// <param name="knowledge">The session's journal, which masks unrevealed facts; null shows them all.</param>
    /// <param name="round">The round being played.</param>
    /// <param name="face">A fighter's portrait for the turn headings.</param>
    internal CombatLogBridge(CombatLogPanel panel, EncounterEvents events, ICreatureKnowledgeProvider? knowledge,
        IReadOnlyList<ICharacter> allies, IReadOnlyList<ICharacter> enemies, Func<int> round, Func<ICharacter, Texture2D?> face)
    {
        ArgumentNullException.ThrowIfNull(events);
        _panel = panel;
        _events = events;
        _knowledge = knowledge;
        _enemies = enemies;
        _round = round;
        _face = face;
        var actors = new List<(string, bool)>();
        foreach (var unit in allies) { _units.Add(unit); actors.Add((unit.Name, false)); }
        foreach (var unit in enemies) { _units.Add(unit); actors.Add((unit.Name, true)); }
        panel.SetActors(actors);
        panel.Cards.FaceOf = name => Find(name) is { } unit ? _face(unit) : null;
        _events.LogEntry += OnEntry;
        _events.SpellResolved += OnSpell;
        foreach (var unit in _units) WatchPersistentDamage(unit);
    }

    private void OnEntry(CombatLogEntry entry)
    {
        if (_disposed || entry.Message is not { } line || EngineSplash.IsMatch(line)) return;
        FlushFlatCheck();
        if (FlatCheckMiss.IsMatch(line)) { _flatCheck = line; return; }
        string? message = line;
        RollBreakdown? breakdown = null;
        if (!entry.IsDetail)
        {
            var attacked = Find(CombatLogFormat.AttackTarget(line));
            _subject = attacked ?? Trailing(line);
            _actor = _units.Where(unit => line.StartsWith(unit.Name + " ", StringComparison.Ordinal))
                .OrderByDescending(unit => unit.Name.Length).FirstOrDefault();
            if (attacked != null && _actor != null && attacked != _actor) AttackTargetNamed?.Invoke(attacked);
        }
        else
        {
            if (entry.Roll != null) breakdown = ModifierBreakdown.FromLog(entry.Roll);
            message = CombatLogMasks.Mask(line, _subject, _enemies, _knowledge);
        }
        if (message != null) _panel.AppendEntry(message, (int)entry.Severity, entry.IsDetail, breakdown, EnemyRoller(line),
            entry.Roll?.BonusBeforeModifiers);
    }

    /// <summary>A failed targeting flat check waiting for the attack it stopped. The engine logs no
    /// title for that attack; its AttackRolled event names it.</summary>
    private string? _flatCheck;

    private static readonly System.Text.RegularExpressions.Regex FlatCheckMiss = new(@"^Flat check DC \d+ \(.+\): miss$");
    private static readonly System.Text.RegularExpressions.Regex AttackOutcome = new(@"(?:: | → ).*$");

    private void FlushFlatCheck()
    {
        if (_flatCheck is not { } line) return;
        _flatCheck = null;
        _panel.AppendEntry(line, (int)CombatLogSeverity.Miss, true);
    }

    /// <summary>The roller's side from its team: the creature the roll line names, else the action's actor.</summary>
    private bool? EnemyRoller(string line)
    {
        if (CombatRoll.Parse(line) is not { } roll) return null;
        var roller = _units.Where(unit => roll.Prefix.StartsWith(unit.Name, StringComparison.Ordinal))
            .OrderByDescending(unit => unit.Name.Length).FirstOrDefault() ?? _actor;
        return roller == null ? null : roller.TeamId != 1;
    }

    /// <summary>The creature the last action title names: an attack's target, or the creature a skill
    /// action title ends with. Its roll and damage lines follow as details.</summary>
    private ICharacter? _subject;

    /// <summary>The creature the last action title starts with.</summary>
    private ICharacter? _actor;

    private ICharacter? Find(string name)
    {
        if (name.Length == 0) return null;
        foreach (var unit in _units)
            if (unit.Name == name) return unit;
        return null;
    }

    private ICharacter? Trailing(string title)
        => _units.Where(unit => title.EndsWith(" " + unit.Name, StringComparison.Ordinal))
            .OrderByDescending(unit => unit.Name.Length).FirstOrDefault();

    internal void Present(BattleEvent evt)
    {
        if (_disposed) return;
        if (evt.Type == BattleEventType.AttackRolled && _flatCheck != null && evt.Description is { } attack)
            _panel.AppendEntry(AttackOutcome.Replace(attack, ""), (int)CombatLogSeverity.ActionHeader, false);
        if (evt.Type is BattleEventType.AttackRolled or BattleEventType.TurnStarted or BattleEventType.TurnEnded) FlushFlatCheck();
        switch (evt.Type)
        {
            case BattleEventType.TurnStarted when evt.Source != null:
                _panel.BeginTurn(evt.Source.Name, _round(), _face(evt.Source));
                break;
            case BattleEventType.TurnDelayed when evt.Source != null && evt.Target != null:
                _panel.AppendEntry($"{evt.Source.Name} delays until after {evt.Target.Name}.", 8, false);
                break;
            // A persistent tick has its own row with the HP pair (CombatLogBridge.Persistent.cs).
            case BattleEventType.DamageDealt when evt.Target != null && evt.IntValue is int damage
                && evt.Damage?.Cause != DamageCause.Persistent:
                string type = evt.DamageType is { } damageType ? $" {damageType.ToString().ToLowerInvariant()}" : "";
                _panel.AppendEntry($"{evt.Target.Name} takes {damage}{type} damage{BombParts(evt)}.", 0, true);
                break;
            case BattleEventType.Healed when evt.Target != null && evt.IntValue is int healing:
                _panel.AppendEntry($"{evt.Target.Name} regains {healing} HP.", 5, true);
                break;
            case BattleEventType.CreatureDied when evt.Source != null:
                _panel.AppendEntry($"{evt.Source.Name} dies.", 0, true);
                break;
            case BattleEventType.MovementStarted when evt.Path == null && !string.IsNullOrWhiteSpace(evt.Description):
                _panel.AppendEntry(InFeet(evt), 8, false);
                break;
        }
    }

    /// <summary>A bomb hit's parts: ": direct 1, splash 1, weakness 3", or ": splash 1".</summary>
    private static string BombParts(BattleEvent evt)
    {
        if (evt.Extra == null || !evt.Extra.ContainsKey(BombEventKeys.Splash)) return "";
        var parts = new List<string>();
        if (evt.Get(BombEventKeys.Direct, 0) is int direct and > 0) parts.Add($"direct {direct}");
        if (evt.Get(BombEventKeys.Splash, 0) is int splash and > 0) parts.Add($"splash {splash}");
        if (evt.Get(BombEventKeys.Weakness, 0) is int weakness and > 0) parts.Add($"weakness {weakness}");
        return parts.Count == 0 ? "" : ": " + string.Join(", ", parts);
    }

    /// <summary>The engine's own splash line; the DamageDealt row carries the same number with its parts.</summary>
    private static readonly System.Text.RegularExpressions.Regex EngineSplash = new(@"^.+ takes \d+ [a-z]+ splash$");

    private static readonly System.Text.RegularExpressions.Regex EngineStride =
        new(@"^(.+) (Strides|Crawls) to \((\d+), (\d+)\)$");

    /// <summary>The engine's AI stride or crawl names a grid coordinate. The log reads the
    /// straight-line distance from the mover's start tile in feet instead.</summary>
    private static string InFeet(BattleEvent evt)
    {
        var match = EngineStride.Match(evt.Description!);
        if (!match.Success || evt.Source == null) return evt.Description!;
        var destination = new PF2e.Vector2Int(int.Parse(match.Groups[3].Value), int.Parse(match.Groups[4].Value));
        int tiles = PF2e.Utilities.AreaCalculator.GetPF2eDistance(evt.Source.GridPosition, destination);
        return $"{match.Groups[1].Value} {match.Groups[2].Value.ToLowerInvariant()} {tiles * MovementActions.FeetPerTile} ft";
    }

    private void OnSpell(SpellCompletionEvent evt)
    {
        if (_disposed || !_units.Contains(evt.Caster) || evt.Context is not { IsPreview: false } ctx
            || ctx.TargetResults == null) return;
        bool save = ctx.Spell.DefenseType is SpellDefenseType.BasicSave or SpellDefenseType.Save;
        bool attack = ctx.Spell.DefenseType == SpellDefenseType.SpellAttack;
        if (!save && !attack) return;
        string cast = $"{evt.Caster.Name} casts {evt.Context.SourceAction?.ActionName}";
        foreach (var target in ctx.TargetResults)
        {
            if (target.Target == null || target.HealingApplied > 0 || target.IsSecondaryDamage) continue;
            // Spell results store degree from the target's perspective. Per-target roll totals
            // are not retained by the engine, so report the resolved degree without inventing dice.
            string result = target.Degree switch {
                DegreeOfSuccess.CriticalSuccess => save ? "critically saves" : "is critically missed",
                DegreeOfSuccess.Success => save ? "saves" : "is missed",
                DegreeOfSuccess.Failure => save ? "fails the save" : "is hit",
                _ => save ? "critically fails the save" : "is critically hit",
            };
            if (target.ConcealmentMiss) result = "is missed due to concealment";
            int severity = target.Degree >= DegreeOfSuccess.Success ? 1 : 4;
            _panel.AppendEntry($"{target.Target.Name} {result}{(save ? $" ({target.EffectiveSaveType ?? ctx.Spell.SaveType})" : "")}.", severity, true);
            if (!save) continue;
            var roll = new CombatRoll($"{target.Target.Name}: {target.EffectiveSaveType ?? ctx.Spell.SaveType} save", 0, "", 0, "DC", 0,
                target.Degree.ToString()) { IsSave = true, HasDie = false, DcMasked = true, EnemyRoll = target.Target.TeamId != 1 };
            SpellSaved?.Invoke(roll with { Card = _panel.Cards.Read(roll, cast) }, cast, RollDamage.From(target.DamageResult));
        }
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        _events.LogEntry -= OnEntry;
        _events.SpellResolved -= OnSpell;
        _panel.Cards.FaceOf = null;
        StopWatchingPersistentDamage();
    }
}
