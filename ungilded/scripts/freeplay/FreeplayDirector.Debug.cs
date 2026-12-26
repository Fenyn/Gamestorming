using System;
using System.IO;
using System.Linq;
using Godot;
using Ungilded.Dev;

namespace Ungilded.Freeplay;

public partial class FreeplayDirector
{
    private string DebugBackupPath => ProjectSettings.GlobalizePath(SavePath) + ".debug-reset-backup";
    private bool DebugCanEdit => OS.IsDebugBuild() && _loaded && _combat?.Session == null;

    public FreeplayDebugState DebugState()
    {
        if (!_loaded) return new(false, false, false, false, false, 1, MaximumLevel, "Freeplay is loading.");
        var progress = Session.Progress;
        var run = progress.Run;
        string summary = $"Roster: level {progress.StartingLevel}  |  {progress.Points} unlock points  |  {progress.Experience} XP\n"
            + $"{progress.Heroes.Count}/{FreeplayRoster.All.Count} characters  |  {progress.Unlocked.Count} unlocked options\n"
            + (run == null ? "No active expedition." : $"Expedition: level {run.Level}  |  {run.Gold} gold  |  {run.Potions} potions  |  day {run.Day}")
            + (!DebugCanEdit ? "\nFinish or leave combat before editing freeplay." : "");
        return new(true, DebugCanEdit, run is { Defeated: false },
            run is { Defeated: false } && run.Level < MaximumLevel && run.Drafts.Count == 0,
            File.Exists(DebugBackupPath), progress.StartingLevel, MaximumLevel, summary);
    }

    /// <summary>The debug UI sends commands here; this host owns persistence and scene replacement.</summary>
    public string ExecuteDebugCommand(FreeplayDebugCommand command, int amount = 0)
    {
        if (!DebugCanEdit) return "Freeplay edits are unavailable during combat.";
        amount = Math.Clamp(amount, 0, 100000);
        var progress = Session.Progress;
        bool needsRun = command is FreeplayDebugCommand.AddGold or FreeplayDebugCommand.AddPotions
            or FreeplayDebugCommand.AdvancePartyLevel or FreeplayDebugCommand.RestoreParty;
        if (needsRun && progress.Run is not { Defeated: false }) return "Start an expedition first.";
        try
        {
            switch (command)
            {
                case FreeplayDebugCommand.AddPoints: progress.Points = AddDebugAmount(progress.Points, amount); break;
                case FreeplayDebugCommand.AddRosterXp:
                    progress.Bank(Math.Min(amount, int.MaxValue - progress.Experience), 0, StartingLevelXp, MaximumLevel); break;
                case FreeplayDebugCommand.SetStartingLevel: progress.StartingLevel = Math.Clamp(amount, 1, MaximumLevel); break;
                case FreeplayDebugCommand.UnlockHeroes: progress.Heroes.UnionWith(FreeplayRoster.All.Select(hero => hero.Id)); break;
                case FreeplayDebugCommand.UnlockOptions: progress.Unlocked.UnionWith(FreeplayOptions.All.Select(option => option.Id)); break;
                case FreeplayDebugCommand.UnlockBlueprints:
                    progress.Blueprints.UnionWith(FreeplayEquipment.Blueprints.Select(item => item.Id));
                    progress.ArmorBlueprints.UnionWith(FreeplayEquipment.ArmorBlueprints.Select(item => item.Id)); break;
                case FreeplayDebugCommand.AddGold: Session.Run.Gold = AddDebugAmount(Session.Run.Gold, amount); break;
                case FreeplayDebugCommand.AddPotions: Session.Run.Potions = AddDebugAmount(Session.Run.Potions, amount); break;
                case FreeplayDebugCommand.AdvancePartyLevel:
                    if (!Session.DebugAdvancePartyLevel()) return "Finish pending level-up choices first, or check the level cap.";
                    break;
                case FreeplayDebugCommand.RestoreParty: Session.DebugRestoreParty(); break;
                case FreeplayDebugCommand.ResetProgress:
                    if (progress.Run != null) Session.Capture();
                    new FreeplaySave(DebugBackupPath).Write(progress);
                    ReplaceDebugProgress(new FreeplayProgress()); break;
                case FreeplayDebugCommand.RestoreBackup:
                    if (!File.Exists(DebugBackupPath)) return "No pre-reset backup exists.";
                    ReplaceDebugProgress(new FreeplaySave(DebugBackupPath).Load()); break;
                default: return "Unknown debug command.";
            }
            if (Session.Progress.Run == null) Session.PrepareBuilds();
            Save();
            if (Session.Progress.Run == null) ShowCamp(); else ShowRun();
            return command switch
            {
                FreeplayDebugCommand.ResetProgress => "Progress reset. The previous save is available through Restore backup.",
                FreeplayDebugCommand.RestoreBackup => "Pre-reset progress restored.",
                FreeplayDebugCommand.AdvancePartyLevel => "Party level increased. Close this menu to choose level-up options.",
                _ => "Applied and saved."
            };
        }
        catch (Exception e)
        {
            GD.PushError($"[Freeplay debug] {e}");
            return $"Could not complete the command: {e.Message}";
        }
    }

    private static int AddDebugAmount(int value, int amount) => (int)Math.Min(int.MaxValue, (long)value + amount);

    private void ReplaceDebugProgress(FreeplayProgress progress)
    {
        // Construct and validate before replacing the running session. Never dispose the old session
        // first: a malformed backup must not strand the director with a disposed exploration runtime.
        var replacement = new FreeplaySession(progress, Session.Rules);
        try
        {
            if (progress.Run == null) replacement.PrepareBuilds();
            _save.Write(progress);
        }
        catch { replacement.Dispose(); throw; }
        CloseField();
        Session.Dispose();
        Session = replacement;
        _selectedHero = "player";
        _campBack = null;
    }
}
