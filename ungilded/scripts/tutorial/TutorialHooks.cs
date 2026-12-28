using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Tutorial;

/// <summary>
/// The control surface an encounter script uses to run a tutorial fight. Set it on
/// <c>CombatScene.Tutorial</c> before <c>StartEncounter</c>; null keeps normal combat unchanged.
/// Plain C#: the scene, the session and the player-turn controller read this state and await the
/// registered callbacks at their pause points. The object outlives encounters, so a director can
/// keep one across a wipe and a restart.
/// </summary>
public sealed partial class TutorialHooks
{
    /// <summary>Raised when the command list, the move tiles, the move hint or the callout change,
    /// so the scene redraws the menu, the board and the card.</summary>
    public event Action? Changed;

    // ---------------------------------------------------------------- 1. Command restriction

    private string[]? _allowedCommands;

    public bool CommandsRestricted => _allowedCommands != null;

    /// <summary>
    /// Only menu entries and sub-entries whose label contains one of <paramref name="allowed"/>
    /// (case-insensitive) stay enabled; every other entry shows disabled, and its hotkey is refused.
    /// A sub-menu row stays enabled while one of its entries is allowed. No names disables every entry.
    /// </summary>
    public void RestrictCommands(params string[] allowed)
    {
        _allowedCommands = allowed.Where(n => !string.IsNullOrWhiteSpace(n)).ToArray();
        Changed?.Invoke();
    }

    public void ClearCommandRestriction()
    {
        _allowedCommands = null;
        Changed?.Invoke();
    }

    /// <summary>The menu label of the Control flyout (AI toggle, automatic reactions, plans).</summary>
    public const string ControlCommand = "Control";

    /// <summary>The menu row that leaves the acting hero to the AI.</summary>
    public const string AutobattleCommand = "Autobattle";

    private bool _controlLocked;

    /// <summary>True keeps the Control flyout closed and takes Autobattle off the menu whatever the
    /// restriction, so a scripted fight cannot hand a hero to the AI or to automatic reactions.</summary>
    public bool ControlLocked
    {
        get => _controlLocked;
        set
        {
            if (_controlLocked == value) return;
            _controlLocked = value;
            Changed?.Invoke();
        }
    }

    /// <summary>True when the menu label may be used under the current restriction.</summary>
    public bool IsCommandAllowed(string label)
    {
        if (_controlLocked && (string.Equals(label, ControlCommand, StringComparison.OrdinalIgnoreCase)
            || string.Equals(label, AutobattleCommand, StringComparison.OrdinalIgnoreCase))) return false;
        if (_allowedCommands == null) return true;
        return _allowedCommands.Any(name => label.Contains(name, StringComparison.OrdinalIgnoreCase));
    }

    // ---------------------------------------------------------------- 2. Move restriction

    private HashSet<PF2eVec>? _moveTiles;

    /// <summary>The only tiles a move may end on, or null when moves are free.</summary>
    public IReadOnlyCollection<PF2eVec>? MoveTiles => _moveTiles;

    /// <summary>The line the forecast slot shows while the move is restricted.</summary>
    public string? MoveHint { get; private set; }

    /// <summary>Raised with the tile of a refused move click. No action is spent.</summary>
    public event Action<PF2eVec>? MoveRefused;

    /// <summary>Only <paramref name="tiles"/> accept a move click. They show as white tiles on the
    /// board; the move bands still draw for the rest.</summary>
    public void RestrictMoveTo(IEnumerable<PF2eVec> tiles, string hint)
    {
        _moveTiles = new HashSet<PF2eVec>(tiles);
        MoveTilesAreHint = false;
        MoveHint = hint;
        Changed?.Invoke();
    }

    /// <summary>True when <see cref="MoveTiles"/> are only a suggestion: every tile accepts a move.</summary>
    public bool MoveTilesAreHint { get; private set; }

    /// <summary>Show <paramref name="tiles"/> as white tiles over the move bands without restricting
    /// the move: every tile accepts a click, and no wrong-tile tip shows.</summary>
    public void HintMoveTo(IEnumerable<PF2eVec> tiles)
    {
        _moveTiles = new HashSet<PF2eVec>(tiles);
        MoveTilesAreHint = true;
        MoveHint = null;
        Changed?.Invoke();
    }

    public void ClearMoveRestriction()
    {
        _moveTiles = null;
        MoveTilesAreHint = false;
        MoveHint = null;
        Changed?.Invoke();
    }

    public bool IsMoveAllowed(PF2eVec tile) => _moveTiles == null || MoveTilesAreHint || _moveTiles.Contains(tile);

    internal void RaiseMoveRefused(PF2eVec tile) => MoveRefused?.Invoke(tile);

    // ---------------------------------------------------------------- 3. Forced dice

    private EncounterRuntime? _runtime;

    /// <summary>The session binds the hooks to its runtime at setup. Forced dice and pause points
    /// then use that runtime's random stream and lifetime.</summary>
    internal void Bind(EncounterRuntime runtime) => _runtime = runtime;

    /// <summary>Release the binding when it still names <paramref name="runtime"/>.</summary>
    internal void Unbind(EncounterRuntime runtime)
    {
        if (ReferenceEquals(_runtime, runtime)) _runtime = null;
    }

    /// <summary>The running encounter's runtime. Forcing dice needs one.</summary>
    private EncounterRuntime BoundRuntime => _runtime
        ?? throw new InvalidOperationException("Tutorial dice need a running encounter. Force them after the session starts.");

    /// <summary>Queue the next d20 results, in order. Any d20 the encounter rolls first takes the
    /// value. Encounter reset and encounter end empty the queue.</summary>
    public void ForceNextD20(params int[] values) => BoundRuntime.Random.EnqueueD20(values);

    /// <summary>Queue one d20, or nothing when it is null (no d20 gives the wanted degree).</summary>
    public void ForceNextD20(int? value)
    {
        if (value is { } d20) ForceNextD20(new[] { d20 });
    }

    /// <summary>Queue the next non-d20 die results (damage, persistent damage), in order.</summary>
    public void ForceNextDice(params int[] values) => BoundRuntime.Random.EnqueueDie(values);

    /// <summary>Empty the running encounter's dice queues. With no encounter there is nothing to clear.</summary>
    public void ClearForcedDice() => _runtime?.Random.ClearAllOverrides();

    private bool HasForcedDice => _runtime is { } runtime && (runtime.Random.HasD20Overrides || runtime.Random.HasDieOverrides);

    /// <summary>Empty both dice queues. A forced value nothing used is a script fault: dev builds
    /// warn with <paramref name="where"/>.</summary>
    public void DiscardForcedDice(string where)
    {
        if (HasForcedDice)
        {
            if (Godot.OS.IsDebugBuild()) Godot.GD.PushWarning($"[TutorialHooks] forced dice left unused at {where}.");
            LeftoverDiceCount++;
        }
        ClearForcedDice();
    }

    /// <summary>How many times <see cref="DiscardForcedDice"/> found unused forced dice. Spikes read it.</summary>
    public int LeftoverDiceCount { get; private set; }

    /// <summary>A d20 that gives <paramref name="degree"/> on the attacker's next Strike against
    /// the target, read from the live attack bonus (MAP, off-guard included) and AC. Null, with a
    /// warning, when no d20 gives it: the roll then stays live.</summary>
    public static int? D20For(ICharacter attacker, ICharacter target, DegreeOfSuccess degree)
        => TutorialDice.ForStrike(attacker, target, degree);

    /// <summary>A d20 that gives <paramref name="degree"/> on the actor's skill action (by
    /// SkillActionCatalog id, e.g. "recall-knowledge") against the target, or null.</summary>
    public static int? D20ForSkill(ICharacter actor, ICharacter target, string actionId, DegreeOfSuccess degree)
        => TutorialDice.ForSkill(actor, target, actionId, degree);

    /// <summary>A d20 that gives <paramref name="degree"/> for a check with this modifier against this DC, or null.</summary>
    public static int? D20ForCheck(int modifier, int dc, DegreeOfSuccess degree)
        => TutorialDice.ForCheck(modifier, dc, degree);

    // ---------------------------------------------------------------- 4. Turn control

    private readonly Dictionary<ICharacter, string> _autoPass = new();
    private readonly Dictionary<(ICharacter Unit, int Round), ScriptedTurn> _scripted = new();

    /// <summary>The character's turns end at once with <paramref name="logLine"/> in the log.</summary>
    public void AutoPass(ICharacter character, string logLine)
    {
        _autoPass[character] = logLine;
    }

    public void ClearAutoPass(ICharacter character) => _autoPass.Remove(character);

    /// <summary>Replace the AI for this enemy in this round (rounds count from 1). Unscripted
    /// enemies, and this one in other rounds, keep their AI.</summary>
    public void ScriptEnemyTurn(ICharacter character, int round, ScriptedTurn turn)
    {
        _scripted[(character, round)] = turn;
    }

    internal string? AutoPassLine(ICharacter character)
        => _autoPass.TryGetValue(character, out string? line) ? line : null;

    /// <summary>The script for this enemy and round. It stays registered, so a restarted fight
    /// replays it.</summary>
    internal ScriptedTurn? ScriptFor(ICharacter character, int round)
        => _scripted.TryGetValue((character, round), out var turn) ? turn : null;

    // ---------------------------------------------------------------- 6. Forced reveal order

    private readonly Dictionary<string, Queue<CreatureKnowledgeField>> _forcedReveals =
        new(StringComparer.OrdinalIgnoreCase);

    /// <summary>The next Recall Knowledge success against this species reveals this field first.
    /// Queue several to fix the order; a critical success takes two queued fields.</summary>
    public void ForceNextReveal(string creatureId, CreatureKnowledgeField field)
    {
        string key = Ungilded.Knowledge.MonsterJournal.Key(creatureId);
        if (!_forcedReveals.TryGetValue(key, out var queue))
            _forcedReveals[key] = queue = new Queue<CreatureKnowledgeField>();
        queue.Enqueue(field);
    }

    /// <summary>Drop every queued reveal, for a reset or a retry.</summary>
    public void ClearForcedReveals() => _forcedReveals.Clear();

    /// <summary>Up to <paramref name="count"/> queued fields for the species, removed from the queue.</summary>
    internal IReadOnlyList<CreatureKnowledgeField> TakeForcedReveals(string? creatureId, int count)
    {
        var taken = new List<CreatureKnowledgeField>();
        if (count <= 0 || !_forcedReveals.TryGetValue(Ungilded.Knowledge.MonsterJournal.Key(creatureId), out var queue))
            return taken;
        while (taken.Count < count && queue.Count > 0) taken.Add(queue.Dequeue());
        return taken;
    }

    // ---------------------------------------------------------------- 7. Hidden fields on the card

    /// <summary>True while the unit card draws the callout beside its ??? rows.</summary>
    public bool CalloutShown { get; private set; }

    public string CalloutText { get; private set; } = "";

    /// <summary>Draw <paramref name="text"/> beside the ??? rows of an enemy's card, or hide it.</summary>
    public void ShowHiddenFieldsCallout(bool show, string text = "")
    {
        CalloutShown = show;
        CalloutText = show ? text : "";
        Changed?.Invoke();
    }
}
