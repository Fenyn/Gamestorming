using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using Ungilded.Fx;
using Ungilded.Knowledge;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>
/// Plays a <see cref="KnowledgeStudy"/> with each Recall Knowledge check of the party. The engine resolves the check first,
/// so a study waits here for the die its log line belongs to. What it teaches goes into the journal as the die lands, and
/// into the log once the study is over. A check that shows no die plays a brief study with its action.
/// </summary>
internal sealed class StudyDirector : IDisposable
{
    private sealed class Entry
    {
        public required ICharacter Actor, Target;
        public required DegreeOfSuccess Degree;
        public CombatRoll? Roll;
        /// <summary>The session handed its reveal over already.</summary>
        public bool Claimed;
        public IReadOnlyList<CreatureKnowledgeField> Fields = Array.Empty<CreatureKnowledgeField>();
        public bool Learned => Degree is DegreeOfSuccess.Success or DegreeOfSuccess.CriticalSuccess;
    }

    private readonly KnowledgeStudy _view;
    private readonly RollDirector _rolls;
    private readonly DiceRollPanel _dice;
    private readonly CombatLogPanel _log;
    private readonly CombatSession _session;
    private readonly EncounterEvents _events;
    private readonly Func<ICharacter, UnitVisual3D?> _find;
    private readonly Func<ICharacter, DegreeOfSuccess, IReadOnlyList<CreatureKnowledgeField>> _reveal;
    private readonly Action<ICharacter, IReadOnlyList<CreatureKnowledgeField>> _learned;
    private readonly List<Entry> _waiting = new();
    private Entry? _playing;
    private (CombatRoll Roll, ulong Frame)? _lastCheck;

    /// <param name="reveal">Writes the check's result into the journal and gives the fields it taught.</param>
    /// <param name="learned">Shows those fields in the log, the journal panel and the card.</param>
    internal StudyDirector(KnowledgeStudy view, RollDirector rolls, DiceRollPanel dice, CombatLogPanel log, CombatSession session,
        Func<ICharacter, UnitVisual3D?> find, Func<ICharacter, DegreeOfSuccess, IReadOnlyList<CreatureKnowledgeField>> reveal,
        Action<ICharacter, IReadOnlyList<CreatureKnowledgeField>> learned)
    {
        (_view, _rolls, _dice, _log, _session, _find, _reveal, _learned) = (view, rolls, dice, log, session, find, reveal, learned);
        _events = session.Runtime!.Events;
        _log.RollObserved += OnRollLogged;
        _events.KnowledgeResolved += OnResolved;
        _rolls.RollStarted += OnRollStarted;
        _rolls.RollLanded += OnRollLanded;
        _view.Ended += OnEnded;
    }

    public void Dispose()
    {
        if (GodotObject.IsInstanceValid(_log)) _log.RollObserved -= OnRollLogged;
        _events.KnowledgeResolved -= OnResolved;
        _rolls.RollStarted -= OnRollStarted;
        _rolls.RollLanded -= OnRollLanded;
        // The fight can end between a check and its die. What it taught still counts.
        if (GodotObject.IsInstanceValid(_view)) _view.Finish();
        _view.Ended -= OnEnded;
        foreach (var entry in _waiting.ToArray()) Show(entry, Learn(entry));
        _waiting.Clear();
    }

    /// <summary>True for an ability whose effect the study replaces.</summary>
    internal static bool Replaces(string abilityId) => abilityId.EndsWith("recall-knowledge", StringComparison.Ordinal);

    private void OnRollLogged(CombatRoll roll, string context, LogSpot spot)
    {
        if (roll.IsSave || roll.IsAttack || roll.EnemyRoll) return;
        _lastCheck = (roll, Engine.GetProcessFrames());
    }

    private void OnResolved(ICharacter actor, ICharacter target, DegreeOfSuccess degree)
    {
        if (actor is not { TeamId: 1 } || string.IsNullOrEmpty(target?.CreatureStats?.KnowledgeId) || !_session.Team1.Contains(actor)) return;
        var entry = new Entry { Actor = actor, Target = target!, Degree = degree };
        // The check logs its line just before it resolves.
        if (_lastCheck is { } check && check.Frame == Engine.GetProcessFrames() && check.Roll.Degree == degree.ToString()
            && _waiting.All(other => other.Roll != check.Roll)) entry.Roll = check.Roll;
        _lastCheck = null;
        _waiting.Add(entry);
    }

    private void OnRollStarted(CombatRoll roll, string context)
    {
        if (_waiting.FirstOrDefault(entry => ReferenceEquals(entry.Roll, roll)) is { } entry) Open(entry, brief: !_dice.AnimationsEnabled || !roll.HasDie);
    }

    private void OnRollLanded(CombatRoll roll, string context)
    {
        if (_playing is { } entry && ReferenceEquals(entry.Roll, roll)) Land(entry);
    }

    private void Open(Entry entry, bool brief)
    {
        _waiting.Remove(entry);
        // Ends a study still on show, whose own entry must be the one it reports.
        _view.Finish();
        _playing = entry;
        _view.Pace = _dice.Pace;
        _view.Begin(_find(entry.Actor), _find(entry.Target), Subject(entry.Target), brief);
    }

    private void Land(Entry entry) => _view.Resolve(entry.Degree, Facts(entry, Learn(entry)));

    private IReadOnlyList<CreatureKnowledgeField> Learn(Entry entry)
        => entry.Learned && (entry.Claimed || _session.TakeReveal(entry.Actor, entry.Target, entry.Degree))
            ? entry.Fields = _session.Query(() => _reveal(entry.Target, entry.Degree)) : entry.Fields;

    private void OnEnded()
    {
        if (_playing is not { } entry) return;
        _playing = null;
        Show(entry, entry.Fields);
    }

    private void Show(Entry entry, IReadOnlyList<CreatureKnowledgeField> fields)
    {
        if (fields.Count > 0) _session.Run(() => _learned(entry.Target, fields));
    }

    /// <summary>Take a reveal the session releases while its study is still to come.</summary>
    /// <returns>False when no study waits for it.</returns>
    internal bool Claim(ICharacter target, DegreeOfSuccess degree)
    {
        if (_waiting.FirstOrDefault(e => !e.Claimed && e.Learned && ReferenceEquals(e.Target, target) && e.Degree == degree) is not { } entry) return false;
        entry.Claimed = true;
        if (entry.Roll == null) PlayBrief(entry);
        return true;
    }

    private void PlayBrief(Entry entry)
    {
        Open(entry, brief: true);
        Land(entry);
    }

    /// <summary>Before the board shows an event: let the study on show end, and play one that has no die.</summary>
    internal async Task Before(BattleEvent evt, CancellationToken token)
    {
        await Settle(token);
        // By a turn's edge every die has rolled, so a study still waiting for one plays without it.
        bool edge = evt.Type is BattleEventType.TurnStarted or BattleEventType.TurnEnded or BattleEventType.EncounterEnded;
        while (_waiting.FirstOrDefault(e => edge || evt.Type == BattleEventType.ActionUsed && e.Roll == null && ReferenceEquals(e.Actor, evt.Source)) is { } entry)
        {
            PlayBrief(entry);
            await Settle(token);
        }
    }

    internal Task Settle(CancellationToken token) => _view.Active ? _view.Settled.WaitAsync(token) : Task.CompletedTask;

    /// <summary>The creature's page as the journal has it now.</summary>
    private StudySubject Subject(ICharacter target)
        => new(_session.Letters.BaseNameFor(target), target.CreatureStats!.Data.CreatureLevel, KnowledgeRevealOrder.Fields.Where(row => BestiaryGate.Known(_session.Knowledge, target, row.Field))
            .Select(row => Fact(target, row.Field)).ToArray());

    private static IReadOnlyList<StudyFact> Facts(Entry entry, IReadOnlyList<CreatureKnowledgeField> fields)
        => fields.Where(field => field != CreatureKnowledgeField.Name).Select(field => Fact(entry.Target, field)).ToArray();

    private static StudyFact Fact(ICharacter target, CreatureKnowledgeField field)
    {
        var stats = target.CreatureStats!;
        var def = stats.SourceDefinition;
        return new StudyFact(field, CreatureFacts.Value(field, def, stats.Data),
            field == CreatureKnowledgeField.Weaknesses && def?.Weaknesses is { } weak && weak.Any() ? DamageColors.For(weak.First().Type) : null);
    }
}
