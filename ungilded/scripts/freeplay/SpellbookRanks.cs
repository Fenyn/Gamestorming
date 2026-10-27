using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Freeplay;

/// <summary>Fixed rank navigation. Available assignment ranks come from its caller.</summary>
public partial class SpellbookRanks : HBoxContainer
{
    public event Action<int>? RankRequested;

    public override void _Ready()
    {
        for (int rank = 0; rank <= 9; rank++)
        {
            int value = rank;
            GetNode<Button>($"%Rank{rank}").Pressed += () => RankRequested?.Invoke(value);
        }
    }

    public void Present(int selectedRank, IReadOnlyList<FreeplaySpellRank> ranks)
    {
        foreach (var rank in ranks)
        {
            var button = GetNode<Button>($"%Rank{rank.Rank}");
            button.Disabled = !rank.IsAvailable;
            button.FocusMode = rank.IsAvailable ? FocusModeEnum.All : FocusModeEnum.None;
            button.SetPressedNoSignal(selectedRank == rank.Rank);
            int? unlockLevel = rank.Slots.Where(s => s.State == FreeplaySpellSlotState.Locked)
                .Select(s => s.UnlockLevel).Min();
            button.TooltipText = rank.IsAvailable ? ""
                : rank.CurrentPositionCount > 0 ? "No spells assigned."
                : unlockLevel.HasValue ? $"Rank {rank.Rank} unlocks at level {unlockLevel}."
                : "This rank is unavailable at this starting level.";
        }
    }
}
