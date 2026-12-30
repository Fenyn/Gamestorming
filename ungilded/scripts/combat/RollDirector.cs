using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Godot;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>
/// Hands each roll to the dice panel as the board plays what it led to. The engine resolves a whole action before its
/// events play, so rolls wait here with the Strike or the damage they belong to. A Strike's roll plays with its attack
/// event, a save or a spell attack with its own damage, and a check or an unhurt save on its own, in engine order.
/// </summary>
internal sealed partial class RollDirector : IDisposable
{
    /// <summary>The resolved Strike (<see cref="StrikeContext"/>) of an attack event the session plays itself.</summary>
    internal const string StrikeKey = "ungilded.strike";

    /// <summary>Seconds a roll waits with the board idle before it plays on its own.</summary>
    private const double IdleSeconds = 0.75;

    private sealed class Entry
    {
        public required CombatRoll Roll;
        public required string Context;
        public LogSpot? Spot;
        /// <summary>Its line in the log, or the action it was made in when it has none.</summary>
        public LogSpot? Place;
        public StrikeContext? Strike;
        public DamageResult? Damage;
        public RollDamage? Healing;
        public ICharacter? Source, Target;
        /// <summary>Events the board had played when the engine made the roll.</summary>
        public int Step;
        public bool Shown, Swung, Spell, DiceThrown;

        public DamageResult? Result => Damage ?? (Strike is { Hit: true } ? Strike.DamageResult : null);
        public bool IsStrike => !Spell && Roll is { IsAttack: true, HasDie: true };
        /// <summary>No event of its own will play it.</summary>
        public bool Loose => !Shown && !IsStrike && Healing == null && !(Result?.TotalDamage > 0);
        /// <summary>A Strike whose blow or damage number is still to come.</summary>
        public bool Open => IsStrike && !(Swung && (Strike is not { Hit: true, SuppressDamageDelivery: false } || Result == null));
    }

    /// <summary>A roll is about to play, and its result and damage are up. Each comes once a roll, with the title of its
    /// action, also when the dice reveal is off or the roll is skipped. A fight that ends mid-roll raises no landing.</summary>
    internal event Action<CombatRoll, string>? RollStarted;
    internal event Action<CombatRoll, string>? RollLanded;

    /// <summary>Seconds before the touchdown at which a swing may start; every swing takes longer than this to land.</summary>
    private const float SwingLead = 0.12f;

    private readonly CenterRoll _dice;
    private readonly CombatLogPanel _log;
    private readonly EncounterEvents _events;
    private readonly SceneTree _tree;
    private readonly Func<string, ICharacter?> _find;
    private readonly Func<CancellationToken> _token;
    private readonly Action _clearBoard;
    private readonly List<Entry> _entries = new();
    private Entry? _onShow;
    private CombatLogEntryView? _placedFor;
    private bool _prompting;

    internal required RollPlacement Placement { get; init; }
    internal required Func<IEnumerable<ICharacter>> Units { get; init; }

    /// <summary>What the board is busy with; a new roll waits for it.</summary>
    internal required Func<Task> BoardMoment { get; init; }

    private int _step, _presenting;
    private double _idle;

    internal RollDirector(CenterRoll dice, CombatLogPanel log, EncounterEvents events, SceneTree tree,
        Func<string, ICharacter?> find, Func<CancellationToken> token, Action clearBoard)
    {
        (_dice, _log, _events, _tree, _find, _token, _clearBoard) = (dice, log, events, tree, find, token, clearBoard);
        _log.RollObserved += Note;
        _events.StrikeResolved += OnStrike;
    }

    /// <summary>Another creature's save against the same action is still to play.</summary>
    private bool SaveWaits(Entry save) => save.Roll.IsSave && _entries.Any(entry => entry != save
        && entry is { Shown: false, Roll: { IsSave: true, HasDie: true } } && entry.Place?.Row == save.Place?.Row);

    public void Dispose()
    {
        _log.RollObserved -= Note;
        _events.StrikeResolved -= OnStrike;
        StopWatchingHealing();
        if (GodotObject.IsInstanceValid(_log)) foreach (var entry in _entries) if (entry.Spot != null) _log.SetHeld(entry.Spot, false);
        _entries.Clear();
        _owed.Clear();
        _onShow = null;
    }

    private void Note(CombatRoll roll, string context, LogSpot spot)
        => Add(new Entry { Roll = roll, Context = context, Spot = spot, Target = roll.IsSave ? _find(roll.Prefix[..Math.Max(0, roll.Prefix.IndexOf(':'))]) : null });

    internal void NoteSpell(CombatRoll roll, string context, LogSpot? spot, DamageResult? damage)
        => Add(new Entry { Roll = roll, Context = context, Spot = spot, Damage = damage, Spell = true });

    internal void NoteHeal(CombatRoll roll, string context, ICharacter source, ICharacter target, RollDamage healing)
        => Add(new Entry { Roll = roll, Context = context, Source = source, Target = target, Healing = healing, Spell = true });

    private void Add(Entry entry)
    {
        entry.Step = _step;
        entry.Place = entry.Spot ?? _log.Newest;
        _entries.Add(entry);
        _idle = 0;
        if (entry.Spot != null) _log.SetHeld(entry.Spot, true);
    }

    private void OnStrike(ResolvedStrikeEvent strike)
    {
        if (strike.Context is { IsPreview: false } ctx) Bind(ctx);
    }

    private Entry? Bind(StrikeContext ctx)
    {
        if (_entries.FirstOrDefault(e => e.Strike == ctx) is { } bound) return bound;
        var entry = _entries.LastOrDefault(e => e.Strike == null && e.IsStrike && e.Roll.Die == ctx.D20Roll && e.Roll.Total == ctx.Total);
        if (entry != null) (entry.Strike, entry.Source, entry.Target) = (ctx, ctx.Attacker, ctx.Defender);
        return entry;
    }

    /// <summary>Damage after a save belongs to the target's own save.</summary>
    internal void NoteDamage(DamageEvent e)
    {
        if (e.Result?.SavingThrowType == null) return;
        var entry = _entries.LastOrDefault(r => r.Roll is { IsSave: true, HasDie: true } && r.Target == e.Target && r.Step == _step);
        if (entry != null) entry.Damage ??= e.Result;
    }

    /// <summary>The log entry a damage event belongs to.</summary>
    internal LogSpot? OwnerOf(BattleEvent evt) => Match(evt)?.Spot;

    private Entry? Match(BattleEvent evt)
    {
        // A reaction's attack event comes while its Strike is still being announced.
        if (evt.Type == BattleEventType.AttackRolled && evt.Get<StrikeContext>(StrikeKey) is { } strikeMade)
            return Bind(strikeMade) is { Swung: false } made ? made : null;
        if (evt.Type == BattleEventType.AttackRolled)
            return _entries.FirstOrDefault(e => !e.Swung && e.Strike is { } strike && strike.Attacker == evt.Source && strike.Defender == evt.Target
                && (evt.Degree == null || strike.Degree == evt.Degree)
                && (evt.Description?.Contains("d20(") != true || evt.Description.Contains($"d20({strike.D20Roll})")));
        if (evt.Type == BattleEventType.Healed)
            return _entries.FirstOrDefault(e => e.Healing != null && e.Source == evt.Source && e.Target == evt.Target);
        if (evt.Type != BattleEventType.DamageDealt || evt.Damage == null) return null;
        if (_entries.LastOrDefault(e => ReferenceEquals(e.Result, evt.Damage)) is { } own) return own;
        return OwedFor(evt);
    }

    /// <summary>Show the roll <paramref name="evt"/> plays out, and first any earlier one that has no event.</summary>
    internal async Task Before(BattleEvent evt)
    {
        _presenting++;
        MatchHealing(evt);
        if (evt.Type is BattleEventType.TurnStarted or BattleEventType.TurnEnded or BattleEventType.EncounterEnded)
        {
            await PlayLoose(_ => true, wait: false);
            _thrown.Clear();
            _healed.Clear();
            if (_presenting == 1)
            {
                _owed.Clear();
                _log.ForgetExpected();
            }
            // A turn can end while its last Strike still plays.
            foreach (var entry in _entries.Where(entry => !entry.Shown || _presenting == 1).ToList())
            {
                Reveal(entry);
                _entries.Remove(entry);
            }
            if (_entries.Count == 0) _dice.Pinned = false;
            await Landed();
            return;
        }
        if (Match(evt) is { } match)
        {
            int index = _entries.IndexOf(match);
            // A hit whose damage comes late has left the list, and so has every roll before it.
            if (index >= 0) await PlayLoose(entry => _entries.IndexOf(entry) < index, wait: false);
            if (match.Strike is { SuppressDamageDelivery: false } next) _owed.RemoveAll(entry => entry.Strike!.Attacker == next.Attacker);
            if (evt.Type == BattleEventType.DamageDealt) match.Damage ??= evt.Damage;
            match.Source ??= evt.Source;
            match.Target ??= evt.Target;
            await Show(match, evt.Type == BattleEventType.AttackRolled ? SwingLead : 0);
            if (evt.Type != BattleEventType.AttackRolled || match.Strike is { Hit: false }) _dice.Pinned = false;
            return;
        }
        _dice.Awaiting = false;
        if (AiActionPacing.IsActionCue(evt.Type))
        {
            _entries.RemoveAll(entry => entry.Swung);
            _thrown.Clear();
            // A save made since the last event is this action's, so it waits for the action to play.
            await PlayLoose(entry => entry.Step < _step || !entry.Roll.IsSave && entry.Roll.HasDie, wait: true);
            _dice.Pinned = false;
        }
        // The check that pushed a column over shows before the column falls.
        // The check that ended or changed something shows before the change.
        else if (evt.Type is BattleEventType.CreatureDied or BattleEventType.ConditionApplied or BattleEventType.ConditionRemoved or BattleEventType.ConditionValueChanged)
            await PlayLoose(_ => true, wait: true);
        else if (evt.Type == BattleEventType.HazardTriggered) await PlayLoose(entry => !entry.Roll.IsSave && entry.Roll.HasDie, wait: true);
        else if (evt.Type == BattleEventType.DamageDealt && _onShow != null
            && (evt.Damage?.Cause == DamageCause.Persistent || evt.Source != _onShow.Source))
        {
            _dice.Release();
            _onShow = null;
        }
        await Landed();
    }

    /// <summary>What the board plays next waits until every result is in the log.</summary>
    private Task Landed() => _dice.WaitForLandingAsync(0, _token());

    internal async Task After(BattleEvent evt)
    {
        if (Match(evt) is { } match)
        {
            if (evt.Type == BattleEventType.AttackRolled) { match.Swung = true; Owe(match); }
            else if (evt.Type == BattleEventType.DamageDealt) Settle(match, evt.Damage);
            if (evt.Type is BattleEventType.DamageDealt or BattleEventType.Healed || !match.Open)
            {
                _entries.Remove(match);
                _dice.Pinned = false;
            }
        }
        _step++;
        await PlayLoose(_ => true, wait: true);
        _presenting--;
        _idle = 0;
    }

    /// <summary>A reaction prompt opens inside an action: show the roll that raised it, and keep it up.</summary>
    internal async Task BeforePrompt()
    {
        _prompting = true;
        if (_entries.LastOrDefault(e => !e.Shown) is { } raised) await Show(raised, stay: true);
        else await _dice.WaitForResultsAsync(_token());
    }

    /// <summary>The prompt is answered. The roll goes on with the next event, or alone when none comes.</summary>
    internal void AfterPrompt() => (_prompting, _idle) = (false, 0);

    /// <summary>A check whose action sends no event still plays.</summary>
    internal void Tick(double delta)
    {
        if (_presenting > 0 || _entries.Count == 0 && !_dice.Awaiting) return;
        _idle += delta;
        if (_idle >= IdleSeconds && !_prompting) _dice.Awaiting = false;
        if (_idle < IdleSeconds || !_entries.Any(e => e.Loose)) return;
        _idle = 0;
        _ = PlayIdle();
    }

    private async Task PlayIdle()
    {
        try { await PlayLoose(_ => true, wait: true); }
        catch (OperationCanceledException) { }
    }

    /// <param name="wait">True stops at a Strike whose blow is still to come.</param>
    private async Task PlayLoose(Func<Entry, bool> pick, bool wait)
    {
        foreach (var entry in _entries.ToList())
        {
            if (wait && entry.Open) return;
            if (!entry.Loose || !pick(entry)) continue;
            // The next save of this action drops in while this one's result flies.
            await Show(entry, SaveWaits(entry) ? _dice.Flights.FlySeconds * _dice.Pace : 0);
            _entries.Remove(entry);
            _dice.Pinned = false;
            if (_dice.AnimationsEnabled && !entry.Roll.HasDie) await PausableDelay.Wait(_tree, _dice.QueuedSaveSeconds * _dice.Pace, _token());
        }
        await Landed();
    }

    /// <summary>Play the roll in the center and see its result into the log.</summary>
    /// <param name="lead">Go on this many seconds before the result touches down.</param>
    /// <param name="stay">Keep the result up in the center, for a reaction prompt.</param>
    private async Task Show(Entry entry, float lead = 0, bool stay = false)
    {
        if (!entry.Shown)
        {
            await BoardMoment().WaitAsync(_token());
            if (_dice.AnimationsEnabled && (entry.Place?.Row != _placedFor || _placedFor == null)) await Placement.CameraRests(_token());
        }
        var damage = Thrown(entry, entry.Healing ?? RollDamage.From(entry.Result));
        bool first = !entry.Shown;
        if (first) RollStarted?.Invoke(entry.Roll, entry.Context);
        _dice.Pinned = true;
        Expect(entry, damage);
        if (_onShow == entry && _dice.Showing == entry.Roll) _dice.SetDamage(damage);
        // Its result is in the log, and it has no more dice to roll.
        else if (!entry.Shown || damage?.Dice.Count > 0)
        {
            // The saves of one area keep their numbers up together.
            bool sameArea = entry.Roll.IsSave && _onShow is { Roll.IsSave: true } last && last.Context == entry.Context;
            if (!entry.Shown && !sameArea) _clearBoard();
            _dice.OneOfMany = entry.Roll.IsSave && (sameArea || SaveWaits(entry));
            if (entry.Place?.Row != _placedFor || _placedFor == null) PlaceRoll(entry);
            _ = _dice.ShowRoll(entry.Roll, entry.Context, damage, settled: entry.Shown, place: entry.Place);
        }
        (_onShow, entry.Shown) = (entry, true);
        _dice.Awaiting = stay;
        await _dice.WaitForResultsAsync(_token());
        if (!stay) await _dice.WaitForLandingAsync(lead, _token());
        Reveal(entry);
        if (first) RollLanded?.Invoke(entry.Roll, entry.Context);
    }

    /// <summary>The dice an area has rolled since the last action began, each with its action.</summary>
    private readonly List<(string Context, IReadOnlyList<DamageDie> Dice)> _thrown = new();

    /// <summary>The damage with its dice, or without them once they have rolled: for this roll, or for another creature
    /// in the same area when the engine rolled once for all of them.</summary>
    private RollDamage? Thrown(Entry entry, RollDamage? damage)
    {
        if (damage == null || damage.Dice.Count == 0) return damage;
        bool shared = entry.Healing != null || entry.Roll.IsSave;
        if (entry.DiceThrown || shared && _thrown.Any(t => t.Context == entry.Context && t.Dice.SequenceEqual(damage.Dice)))
            return damage with { Dice = Array.Empty<DamageDie>() };
        entry.DiceThrown = true;
        if (shared) _thrown.Add((entry.Context, damage.Dice));
        return damage;
    }

    private void Reveal(Entry entry)
    {
        if (entry.Spot != null && !_dice.Delivers(entry.Spot)) _log.SetHeld(entry.Spot, false);
    }
}
