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

    /// <summary>A spell's result on one target: its save or the spell attack, with the damage it led to. The engine
    /// keeps no die for either.</summary>
    internal event Action<CombatRoll, string, LogSpot?, DamageResult?>? SpellRolled;

    /// <summary>A spell's healing of one creature, with the caster first.</summary>
    internal event Action<CombatRoll, string, ICharacter, ICharacter, RollDamage>? SpellHealed;

    /// <summary>The action a damage event belongs to, when that is not the newest one in the log.</summary>
    internal Func<BattleEvent, LogSpot?>? OwnerOf { get; set; }

    private (ICharacter Target, LogSpot? Owner)? _lastHurt;

    /// <summary>The last damage of the turn and the creature that dealt it, or null for persistent damage and the like.</summary>
    private (ICharacter Target, ICharacter? By)? _lastBlow;

    private readonly Dictionary<ICharacter, string> _killers = new();

    /// <summary>The creature the log named as the hero's killer, or empty.</summary>
    internal string KillerOf(ICharacter hero) => _killers.GetValueOrDefault(hero, "");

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
            if (line.Contains(" casts ", StringComparison.Ordinal)) _spared.Clear();
            var attacked = Find(CombatLogFormat.AttackTarget(line));
            _subject = attacked ?? Trailing(line);
            _actor = _units.Where(unit => line.StartsWith(unit.Name + " ", StringComparison.Ordinal))
                .OrderByDescending(unit => unit.Name.Length).FirstOrDefault();
            if (attacked != null && _actor != null && attacked != _actor) AttackTargetNamed?.Invoke(attacked);
        }
        else
        {
            if (Spared.Match(line) is { Success: true } spared) _spared.Add(spared.Groups["who"].Value);
            if (entry.Roll != null) breakdown = ModifierBreakdown.FromLog(entry.Roll);
            message = CombatLogMasks.Mask(line, _subject, _enemies, _knowledge);
        }
        if (message == null) return;
        var spot = _panel.AppendEntry(message, (int)entry.Severity, entry.IsDetail, breakdown, EnemyRoller(line),
            entry.Roll?.BonusBeforeModifiers, against: entry.IsDetail ? SavedAgainst(line) : "");
        if (!entry.IsDetail && entry.Severity is (CombatLogSeverity.ActionHeader or CombatLogSeverity.Reaction)) WaitForBoard(spot.Row);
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
        if (evt.Type is BattleEventType.TurnStarted or BattleEventType.TurnEnded) (_lastHurt, _lastBlow) = (null, null);
        if (evt is { Type: BattleEventType.DamageDealt, Target: { } hurt })
            _lastBlow = (hurt, evt.Damage?.Cause == DamageCause.Persistent || evt.Source == hurt ? null : evt.Source);
        switch (evt.Type)
        {
            case BattleEventType.TurnStarted when evt.Source != null:
                BeginTurn(evt.Source);
                break;
            case BattleEventType.TurnDelayed when evt.Source != null && evt.Target != null:
                _panel.AppendEntry($"{evt.Source.Name} delays until after {evt.Target.Name}.", 8, false);
                break;
            // A persistent tick has its own row with the HP pair (CombatLogBridge.Persistent.cs).
            case BattleEventType.DamageDealt when evt.Target != null && evt.IntValue is int damage
                && evt.Damage?.Cause != DamageCause.Persistent:
                string type = evt.DamageType is { } damageType ? $" {damageType.ToString().ToLowerInvariant()}" : "";
                _lastHurt = (evt.Target, OwnerOf?.Invoke(evt));
                _panel.AppendEntry($"{evt.Target.Name} takes {damage}{type} damage{BombParts(evt)}.", 0, true,
                    dice: evt.Damage == null ? null : DamageRoll.From(evt.Damage), under: _lastHurt.Value.Owner);
                break;
            case BattleEventType.Healed when evt.Target != null && evt.IntValue is int healing:
                _panel.AppendEntry($"{evt.Target.Name} regains {healing} HP.", 5, true);
                break;
            case BattleEventType.CreatureDied when evt.Source is { TeamId: 1, CreatureStats: null } hero:
                if (_lastBlow is { By: { } killer } blow && blow.Target == hero) _killers[hero] = killer.Name;
                _panel.AppendDeath(KillerOf(hero) is { Length: > 0 } by ? $"{by} kills {hero.Name}." : $"{hero.Name} dies.");
                break;
            case BattleEventType.CreatureDied when evt.Source != null:
                bool struck = _lastHurt?.Target == evt.Source;
                // A death with another cause than the newest action gets a line of its own.
                _panel.AppendEntry($"{evt.Source.Name} dies.", 0, struck || _panel.NewestNames(evt.Source.Name), under: struck ? _lastHurt?.Owner : null);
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

    /// <summary>The engine's reasons for leaving a creature out of a spell: "Giant Rat A is immune to fire effects".</summary>
    private static readonly System.Text.RegularExpressions.Regex Spared = new(@"^(?<who>.+?) (?:is immune to|does not hear) .+$");

    /// <summary>The creatures the engine gave such a reason for since the last cast began.</summary>
    private readonly HashSet<string> _spared = new();

    /// <summary>True when a save spell left the creature alone before any save. The engine keeps its default degree, a
    /// critical success, for it. A result set without a die, such as an assigned failure, did something to the target.</summary>
    internal static bool NeverSaved(SpellTargetResult result)
        => result.RollKind == null && !result.ConcealmentMiss && !result.TargetAffected && !result.ConditionApplied
            && result.HealingApplied == 0 && result.DamageResult is not { TotalDamage: > 0 };

    private void OnSpell(SpellCompletionEvent evt)
    {
        if (_disposed || !_units.Contains(evt.Caster) || evt.Context is not { IsPreview: false } ctx
            || ctx.TargetResults == null) return;
        bool save = ctx.Spell.DefenseType is SpellDefenseType.BasicSave or SpellDefenseType.Save;
        bool attack = ctx.Spell.DefenseType == SpellDefenseType.SpellAttack;
        string cast = $"{evt.Caster.Name} casts {evt.Context.SourceAction?.ActionName}";
        foreach (var target in ctx.TargetResults)
        {
            if (target.Target == null) continue;
            var sides = new RollCard(_panel.Cards.Side(evt.Caster.Name), _panel.Cards.Side(target.Target.Name), ctx.SourceAction?.ActionName ?? "");
            var sure = new CombatRoll("", 0, "", 0, "DC", 0, nameof(DegreeOfSuccess.Success)) { HasDie = false, EnemyRoll = evt.Caster.TeamId != 1, Card = sides };
            if (target.HealingApplied > 0)
                SpellHealed?.Invoke(sure with { Word = "Healed" }, cast, evt.Caster, target.Target, RollDamage.Healing(target.HealingApplied, ctx.SharedHealingRoll));
            else if (!save && !attack && !target.IsSecondaryDamage && target.DamageResult is { TotalDamage: > 0 } sureHit)
                SpellRolled?.Invoke(sure with { Word = "Hit" }, cast, null, sureHit);
        }
        if (!save && !attack) return;
        foreach (var target in ctx.TargetResults)
        {
            if (target.Target == null || target.HealingApplied > 0 || target.IsSecondaryDamage) continue;
            if (save && NeverSaved(target))
            {
                if (!_spared.Contains(target.Target.Name))
                    _panel.AppendEntry($"{target.Target.Name} is unaffected.", (int)CombatLogSeverity.Info, true);
                continue;
            }
            // A spell result keeps its degree from the target's side, a spell attack's included.
            string result = target.Degree switch {
                DegreeOfSuccess.CriticalSuccess => save ? "critically saves" : "is critically missed",
                DegreeOfSuccess.Success => save ? "saves" : "is missed",
                DegreeOfSuccess.Failure => save ? "fails the save" : "is hit",
                _ => save ? "critically fails the save" : "is critically hit",
            };
            if (target.ConcealmentMiss) result = "is missed due to concealment";
            int severity = target.Degree >= DegreeOfSuccess.Success ? 1 : 4;
            string saveName = $"{target.EffectiveSaveType ?? ctx.Spell.SaveType}";
            // The engine names no roll when an automatic result, an immunity or a flat check decided it.
            int die = target.NaturalRoll ?? 0, total = target.RollTotal ?? 0;
            var made = new CombatRoll(attack ? "Spell attack" : $"{saveName} save", die, $"{total - die:+0;-0;+0}", total, attack ? "AC" : "DC", 0,
                (attack ? DegreeOfSuccess.CriticalSuccess - (int)target.Degree : target.Degree).ToString())
                { IsSave = save, HasDie = target.RollKind != null, DcMasked = true, EnemyRoll = (attack ? evt.Caster : target.Target).TeamId != 1 };
            if (made.HasDie && target.Breakdown is { } named) made = made.WithEngineBreakdown(named.BonusBeforeModifiers, ModifierBreakdown.FromLog(named));
            var spot = _panel.AppendEntry($"{target.Target.Name} {result}{(save ? $" ({saveName})" : "")}.", severity, true,
                spellRoll: made.HasDie && !target.ConcealmentMiss ? made : null);
            if (target.ConcealmentMiss) continue;
            if (attack)
            {
                var card = new RollCard(_panel.Cards.Side(evt.Caster.Name), _panel.Cards.Side(target.Target.Name), ctx.SourceAction?.ActionName ?? "");
                SpellRolled?.Invoke(made with { Card = card }, cast, spot, target.DamageResult);
                continue;
            }
            var roll = made with { Prefix = $"{target.Target.Name}: {made.Prefix}" };
            SpellRolled?.Invoke(roll with { Card = _panel.Cards.Read(roll, cast) }, cast, spot, target.DamageResult);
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
