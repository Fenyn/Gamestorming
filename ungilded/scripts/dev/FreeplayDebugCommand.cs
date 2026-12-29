namespace Ungilded.Dev;

public enum FreeplayDebugCommand
{
    AddRosterXp, SetStartingLevel, UnlockHeroes, UnlockOptions, UnlockBlueprints,
    AddGold, AddPotions, AdvancePartyLevel, RestoreParty, ResetProgress, RestoreBackup
}

public sealed record FreeplayDebugState(bool Available, bool CanEdit, bool HasRun, bool CanLevel,
    bool HasBackup, int StartingLevel, int MaximumLevel, string Summary);
