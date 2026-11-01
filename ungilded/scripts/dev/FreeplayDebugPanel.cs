using System;
using Godot;

namespace Ungilded.Dev;

/// <summary>Debug controls only. The freeplay host owns mutations, saves, and live-session state.</summary>
public partial class FreeplayDebugPanel : VBoxContainer
{
    public event Action<FreeplayDebugCommand, int>? CommandRequested;
    private Label _summary = null!, _result = null!;
    private SpinBox _amount = null!, _level = null!;
    private ConfirmationDialog _confirm = null!;
    private FreeplayDebugCommand? _pending;
    private FreeplayDebugState? _state;

    public override void _Ready()
    {
        _summary = GetNode<Label>("%DebugSummary");
        _result = GetNode<Label>("%DebugResult");
        _amount = GetNode<SpinBox>("%GrantAmount");
        _level = GetNode<SpinBox>("%StartingLevel");
        _confirm = GetNode<ConfirmationDialog>("%DebugConfirm");
        Wire("AddPoints", FreeplayDebugCommand.AddPoints, () => (int)_amount.Value);
        Wire("AddRosterXp", FreeplayDebugCommand.AddRosterXp, () => (int)_amount.Value);
        Wire("SetStartingLevel", FreeplayDebugCommand.SetStartingLevel, () => (int)_level.Value);
        Wire("UnlockHeroes", FreeplayDebugCommand.UnlockHeroes);
        Wire("UnlockOptions", FreeplayDebugCommand.UnlockOptions);
        Wire("UnlockBlueprints", FreeplayDebugCommand.UnlockBlueprints);
        Wire("AddGold", FreeplayDebugCommand.AddGold, () => (int)_amount.Value);
        Wire("AddPotions", FreeplayDebugCommand.AddPotions, () => (int)_amount.Value);
        Wire("AdvancePartyLevel", FreeplayDebugCommand.AdvancePartyLevel);
        Wire("RestoreParty", FreeplayDebugCommand.RestoreParty);
        GetNode<Button>("%ResetProgress").Pressed += () => Confirm(FreeplayDebugCommand.ResetProgress,
            "Reset all freeplay progress?",
            "Ends the expedition and clears points, levels, unlocks, builds, achievements and bestiary progress.\nA copy of the current save will replace the previous pre-reset backup.");
        GetNode<Button>("%RestoreBackup").Pressed += () => Confirm(FreeplayDebugCommand.RestoreBackup,
            "Restore pre-reset progress?", "Replaces current freeplay progress and the expedition with the latest pre-reset backup.");
        _confirm.Confirmed += () =>
        {
            var command = _pending;
            _pending = null;
            if (command.HasValue) CommandRequested?.Invoke(command.Value, 0);
        };
        _confirm.Canceled += () => _pending = null;
    }

    private void Wire(string name, FreeplayDebugCommand command, Func<int>? amount = null)
        => GetNode<Button>("%" + name).Pressed += () => CommandRequested?.Invoke(command, amount?.Invoke() ?? 0);

    private void Confirm(FreeplayDebugCommand command, string title, string text)
    {
        if (_state?.CanEdit != true) return;
        _pending = command;
        _confirm.Title = title;
        _confirm.DialogText = text;
        _confirm.PopupCentered(new Vector2I(640, 190));
    }

    public void CancelConfirmation()
    {
        _pending = null;
        _confirm.Hide();
    }

    public void Present(FreeplayDebugState state, string result = "")
    {
        _state = state;
        _summary.Text = state.Summary;
        _result.Text = result;
        _level.MaxValue = state.MaximumLevel;
        _level.Value = state.StartingLevel;
        foreach (var command in Enum.GetValues<FreeplayDebugCommand>())
        {
            bool enabled = state.CanEdit;
            if (command is FreeplayDebugCommand.AddGold or FreeplayDebugCommand.AddPotions
                or FreeplayDebugCommand.RestoreParty) enabled &= state.HasRun;
            if (command == FreeplayDebugCommand.AdvancePartyLevel) enabled &= state.CanLevel;
            if (command == FreeplayDebugCommand.RestoreBackup) enabled &= state.HasBackup;
            GetNode<Button>("%" + command).Disabled = !enabled;
        }
    }
}
