using System;
using System.Threading.Tasks;
using PF2e.Core;
using PF2e.Events;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using Ungilded.UI;

namespace Ungilded.Combat;

/// <summary>Checks the engine's log leaves unnamed: what a save was made against, and a dying creature's recovery check,
/// which has no line at all.</summary>
internal sealed partial class CombatLogBridge
{
    private sealed class SaveWatch(CombatLogBridge bridge) : IRuleEventHandler<SavingThrowContext>
    {
        public void HandleEvent(SavingThrowContext save)
        {
            if (!save.IsPreview) bridge._saving = (save.Saver, save.SourceAction?.ActionName ?? "");
        }
    }

    /// <summary>What the board is busy with, such as a hero going down. A new action's row waits for it.</summary>
    internal Func<Task>? BoardMoment { get; set; }

    private async void WaitForBoard(CombatLogEntryView row)
    {
        if (BoardMoment?.Invoke() is not { IsCompleted: false } moment) return;
        _panel.SetWaiting(row, true);
        await Task.WhenAny(moment);
        if (Godot.GodotObject.IsInstanceValid(_panel)) _panel.SetWaiting(row, false);
    }

    /// <summary>The save now being made. Its line follows it.</summary>
    private (ICharacter Saver, string Source)? _saving;

    /// <summary>The creature whose turn the log has already opened, for its recovery check.</summary>
    private ICharacter? _opened;

    private void WatchChecks(ICharacter unit)
    {
        if (unit.RuleEvents is { } rules)
        {
            var saves = new SaveWatch(this);
            rules.Subscribe(saves);
            _persistentUnsubscribers.Add(() => rules.Unsubscribe(saves));
        }
        if (unit.Health?.DyingSystem is not { } dying) return;
        dying.OnRecoveryCheck += OnRecoveryCheck;
        _persistentUnsubscribers.Add(() => dying.OnRecoveryCheck -= OnRecoveryCheck);
    }

    /// <summary>What the save on <paramref name="line"/> was made against, or empty when its action already names it.</summary>
    private string SavedAgainst(string line)
    {
        if (CombatLogSentence.ReadSave(line) == null || _saving is not { } save || !line.StartsWith(save.Saver.Name + ":", StringComparison.Ordinal)) return "";
        _saving = null;
        return _panel.LastTitle.Contains(save.Source, StringComparison.OrdinalIgnoreCase) ? "" : save.Source;
    }

    /// <summary>The check comes as the creature's turn starts, before the board plays the turn or the death.</summary>
    private void OnRecoveryCheck(RecoveryCheckEvent check)
    {
        if (_disposed) return;
        _lastHurt = null;
        BeginTurn(check.Character);
        _opened = check.Character;
        _panel.AppendEntry($"{check.Character.Name} makes a recovery check", (int)CombatLogSeverity.ActionHeader, false);
        _panel.AppendEntry($"Recovery check: {check.Roll} + 0 = {check.Roll} vs DC ? → {check.Degree}", (int)CombatLogSeverity.Info, true,
            enemyRoll: check.Character.TeamId != 1);
    }

    private void BeginTurn(ICharacter unit)
    {
        if (_opened != unit) _panel.BeginTurn(unit.Name, _round(), _face(unit));
        _opened = null;
    }
}
